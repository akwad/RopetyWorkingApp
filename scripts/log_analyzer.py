#!/usr/bin/env python3
"""
Log Analyzer for Robopety Incident Response
Analyzes Google Cloud logs for security incidents

Usage: python scripts/log_analyzer.py [--hours 24] [--output report.txt]
"""

import argparse
import json
import subprocess
from collections import Counter, defaultdict
from datetime import datetime, timedelta
import sys

class Colors:
    RED = '\033[91m'
    YELLOW = '\033[93m'
    GREEN = '\033[92m'
    BLUE = '\033[94m'
    END = '\033[0m'
    BOLD = '\033[1m'

def run_gcloud_command(filter_str, limit=1000, freshness='1h'):
    """Run gcloud logging command and return JSON results"""
    cmd = [
        'gcloud', 'logging', 'read',
        filter_str,
        '--limit', str(limit),
        '--format', 'json',
        '--freshness', freshness
    ]
    
    try:
        result = subprocess.run(cmd, capture_output=True, text=True, check=True)
        if result.stdout:
            return json.loads(result.stdout)
        return []
    except subprocess.CalledProcessError as e:
        print(f"{Colors.RED}Error running gcloud command: {e}{Colors.END}")
        return []
    except json.JSONDecodeError:
        print(f"{Colors.RED}Error parsing JSON output{Colors.END}")
        return []

def analyze_failed_logins(hours=1):
    """Analyze failed login attempts"""
    print(f"\n{Colors.BOLD}Analyzing Failed Login Attempts...{Colors.END}")
    
    filter_str = 'resource.type="gae_app" AND textPayload:"Invalid credentials"'
    logs = run_gcloud_command(filter_str, limit=500, freshness=f'{hours}h')
    
    if not logs:
        print(f"{Colors.GREEN}No failed login attempts found{Colors.END}")
        return {}
    
    ip_counts = Counter()
    email_attempts = defaultdict(list)
    
    for log in logs:
        if 'httpRequest' in log and 'remoteIp' in log['httpRequest']:
            ip = log['httpRequest']['remoteIp']
            ip_counts[ip] += 1
            timestamp = log.get('timestamp', 'Unknown')
            email_attempts[ip].append(timestamp)
    
    print(f"\nTotal failed login attempts: {len(logs)}")
    print(f"Unique IP addresses: {len(ip_counts)}")
    print(f"\n{Colors.YELLOW}Top 10 IPs by failed login count:{Colors.END}")
    
    results = {}
    for ip, count in ip_counts.most_common(10):
        color = Colors.RED if count > 10 else Colors.YELLOW if count > 5 else Colors.END
        print(f"  {color}{ip}: {count} attempts{Colors.END}")
        results[ip] = count
        
        if count > 10:
            print(f"    {Colors.RED}⚠ ALERT: Possible brute force attack{Colors.END}")
    
    return results

def analyze_errors(hours=1):
    """Analyze application errors"""
    print(f"\n{Colors.BOLD}Analyzing Application Errors...{Colors.END}")
    
    filter_str = 'resource.type="gae_app" AND severity>=ERROR'
    logs = run_gcloud_command(filter_str, limit=500, freshness=f'{hours}h')
    
    if not logs:
        print(f"{Colors.GREEN}No errors found{Colors.END}")
        return {}
    
    error_types = Counter()
    error_messages = defaultdict(int)
    
    for log in logs:
        severity = log.get('severity', 'UNKNOWN')
        text = log.get('textPayload', '') or log.get('jsonPayload', {}).get('message', '')
        
        # Categorize errors
        if 'pymysql' in text or 'database' in text.lower():
            error_types['Database Error'] += 1
        elif 'SQL' in text:
            error_types['SQL Error'] += 1
            if 'syntax' in text.lower():
                print(f"  {Colors.RED}⚠ ALERT: Possible SQL injection attempt detected{Colors.END}")
        elif '500' in text or 'Internal Server Error' in text:
            error_types['500 Internal Server Error'] += 1
        else:
            error_types['Other'] += 1
        
        # Collect error messages
        if text and len(text) < 100:
            error_messages[text[:80]] += 1
    
    print(f"\nTotal errors: {len(logs)}")
    print(f"\n{Colors.YELLOW}Error breakdown:{Colors.END}")
    for error_type, count in error_types.most_common():
        print(f"  {error_type}: {count}")
    
    print(f"\n{Colors.YELLOW}Most common error messages:{Colors.END}")
    for msg, count in list(error_messages.most_common(5)):
        print(f"  ({count}x) {msg}")
    
    return dict(error_types)

def analyze_unauthorized_access(hours=1):
    """Analyze unauthorized access attempts"""
    print(f"\n{Colors.BOLD}Analyzing Unauthorized Access Attempts...{Colors.END}")
    
    filter_str = 'resource.type="gae_app" AND httpRequest.status=401'
    logs = run_gcloud_command(filter_str, limit=500, freshness=f'{hours}h')
    
    if not logs:
        print(f"{Colors.GREEN}No unauthorized access attempts found{Colors.END}")
        return {}
    
    ip_counts = Counter()
    url_counts = Counter()
    
    for log in logs:
        if 'httpRequest' in log:
            http = log['httpRequest']
            if 'remoteIp' in http:
                ip_counts[http['remoteIp']] += 1
            if 'requestUrl' in http:
                url_counts[http['requestUrl']] += 1
    
    print(f"\nTotal 401 errors: {len(logs)}")
    print(f"\n{Colors.YELLOW}Top IPs with 401 errors:{Colors.END}")
    for ip, count in ip_counts.most_common(10):
        print(f"  {ip}: {count}")
    
    print(f"\n{Colors.YELLOW}Most targeted URLs:{Colors.END}")
    for url, count in url_counts.most_common(5):
        print(f"  {url}: {count}")
    
    return dict(ip_counts)

def analyze_sql_injection_attempts(hours=1):
    """Look for potential SQL injection attempts"""
    print(f"\n{Colors.BOLD}Analyzing Potential SQL Injection Attempts...{Colors.END}")
    
    filter_str = 'resource.type="gae_app" AND (textPayload:"SELECT" OR textPayload:"INSERT" OR textPayload:"DELETE" OR textPayload:"DROP" OR textPayload:"UNION")'
    logs = run_gcloud_command(filter_str, limit=200, freshness=f'{hours}h')
    
    suspicious_logs = []
    for log in logs:
        text = log.get('textPayload', '')
        # Filter out legitimate database logs
        if 'query =' in text.lower():
            continue  # Legitimate query logging
        
        # Look for SQL keywords in user input
        if any(keyword in text.upper() for keyword in ['SELECT', 'INSERT', 'DELETE', 'DROP', 'UNION', '--', ';--']):
            suspicious_logs.append(log)
    
    if suspicious_logs:
        print(f"{Colors.RED}⚠ WARNING: {len(suspicious_logs)} potential SQL injection attempts detected{Colors.END}")
        
        ip_counts = Counter()
        for log in suspicious_logs:
            if 'httpRequest' in log and 'remoteIp' in log['httpRequest']:
                ip = log['httpRequest']['remoteIp']
                ip_counts[ip] += 1
        
        print(f"\n{Colors.YELLOW}Source IPs:{Colors.END}")
        for ip, count in ip_counts.most_common():
            print(f"  {Colors.RED}{ip}: {count} attempts{Colors.END}")
        
        return dict(ip_counts)
    else:
        print(f"{Colors.GREEN}No SQL injection attempts detected{Colors.END}")
        return {}

def analyze_traffic_patterns(hours=1):
    """Analyze traffic patterns for anomalies"""
    print(f"\n{Colors.BOLD}Analyzing Traffic Patterns...{Colors.END}")
    
    filter_str = 'resource.type="gae_app"'
    logs = run_gcloud_command(filter_str, limit=2000, freshness=f'{hours}h')
    
    if not logs:
        print("No logs available")
        return {}
    
    ip_requests = Counter()
    user_agents = Counter()
    status_codes = Counter()
    
    for log in logs:
        if 'httpRequest' in log:
            http = log['httpRequest']
            
            if 'remoteIp' in http:
                ip_requests[http['remoteIp']] += 1
            
            if 'userAgent' in http:
                ua = http['userAgent']
                # Check for suspicious user agents
                if any(bot in ua.lower() for bot in ['sqlmap', 'nikto', 'nmap', 'masscan', 'scanner']):
                    user_agents[ua] += 1
            
            if 'status' in http:
                status_codes[str(http['status'])] += 1
    
    print(f"\nTotal requests analyzed: {len(logs)}")
    
    # Check for unusually high request rates
    print(f"\n{Colors.YELLOW}Top requesters:{Colors.END}")
    for ip, count in ip_requests.most_common(10):
        color = Colors.RED if count > 100 else Colors.YELLOW if count > 50 else Colors.END
        print(f"  {color}{ip}: {count} requests{Colors.END}")
        if count > 100:
            print(f"    {Colors.RED}⚠ Possible DDoS or bot activity{Colors.END}")
    
    # Suspicious user agents
    if user_agents:
        print(f"\n{Colors.RED}⚠ Suspicious User Agents Detected:{Colors.END}")
        for ua, count in user_agents.most_common():
            print(f"  {ua}: {count}")
    
    # Status code distribution
    print(f"\n{Colors.YELLOW}Status Code Distribution:{Colors.END}")
    for status, count in status_codes.most_common():
        print(f"  {status}: {count}")
    
    return dict(ip_requests)

def generate_summary_report(hours, output_file=None):
    """Generate comprehensive security analysis report"""
    print(f"\n{Colors.BLUE}{Colors.BOLD}=" * 50)
    print(f"Robopety Security Log Analysis")
    print(f"Time Range: Last {hours} hours")
    print(f"Generated: {datetime.now()}")
    print("=" * 50)
    print(f"{Colors.END}")
    
    # Run all analyses
    failed_logins = analyze_failed_logins(hours)
    errors = analyze_errors(hours)
    unauthorized = analyze_unauthorized_access(hours)
    sql_injection = analyze_sql_injection_attempts(hours)
    traffic = analyze_traffic_patterns(hours)
    
    # Generate recommendations
    print(f"\n{Colors.BOLD}RECOMMENDATIONS:{Colors.END}")
    
    recommendations = []
    
    # Check failed logins
    high_failed_logins = [ip for ip, count in failed_logins.items() if count > 10]
    if high_failed_logins:
        recommendations.append(f"{Colors.RED}• Block IPs with excessive failed logins: {', '.join(high_failed_logins[:3])}{Colors.END}")
    
    # Check for SQL injection
    if sql_injection:
        recommendations.append(f"{Colors.RED}• URGENT: Investigate SQL injection attempts from: {', '.join(list(sql_injection.keys())[:3])}{Colors.END}")
        recommendations.append(f"{Colors.RED}• Review database.py for SQL injection vulnerabilities{Colors.END}")
    
    # Check traffic
    high_traffic_ips = [ip for ip, count in traffic.items() if count > 200]
    if high_traffic_ips:
        recommendations.append(f"{Colors.YELLOW}• Review high-volume traffic from: {', '.join(high_traffic_ips[:3])}{Colors.END}")
    
    # Check errors
    if 'Database Error' in errors and errors['Database Error'] > 10:
        recommendations.append(f"{Colors.YELLOW}• Investigate database connectivity issues{Colors.END}")
    
    if recommendations:
        for rec in recommendations:
            print(rec)
    else:
        print(f"{Colors.GREEN}• No immediate security concerns detected{Colors.END}")
        print(f"{Colors.GREEN}• Continue monitoring for anomalies{Colors.END}")
    
    # Save report if requested
    if output_file:
        with open(output_file, 'w') as f:
            f.write(f"Robopety Security Analysis Report\n")
            f.write(f"=" * 50 + "\n")
            f.write(f"Generated: {datetime.now()}\n")
            f.write(f"Time Range: Last {hours} hours\n\n")
            
            f.write(f"FAILED LOGINS: {sum(failed_logins.values())}\n")
            for ip, count in failed_logins.items():
                f.write(f"  {ip}: {count}\n")
            
            f.write(f"\nERRORS: {sum(errors.values())}\n")
            for error_type, count in errors.items():
                f.write(f"  {error_type}: {count}\n")
            
            f.write(f"\nRECOMMENDATIONS:\n")
            for rec in recommendations:
                # Strip color codes for file
                clean_rec = rec.replace(Colors.RED, '').replace(Colors.YELLOW, '').replace(Colors.GREEN, '').replace(Colors.END, '')
                f.write(f"{clean_rec}\n")
        
        print(f"\n{Colors.GREEN}Report saved to: {output_file}{Colors.END}")

def main():
    parser = argparse.ArgumentParser(description='Analyze Robopety logs for security incidents')
    parser.add_argument('--hours', type=int, default=1, help='Hours of logs to analyze (default: 1)')
    parser.add_argument('--output', type=str, help='Output file for report')
    parser.add_argument('--failed-logins', action='store_true', help='Only analyze failed logins')
    parser.add_argument('--errors', action='store_true', help='Only analyze errors')
    parser.add_argument('--sql-injection', action='store_true', help='Only check SQL injection')
    
    args = parser.parse_args()
    
    if args.failed_logins:
        analyze_failed_logins(args.hours)
    elif args.errors:
        analyze_errors(args.hours)
    elif args.sql_injection:
        analyze_sql_injection_attempts(args.hours)
    else:
        # Full analysis
        generate_summary_report(args.hours, args.output)

if __name__ == "__main__":
    main()



