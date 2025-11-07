#!/usr/bin/env python3
"""
Security Audit Script for Robopety
Scans the codebase for common security vulnerabilities

Usage: python scripts/security_audit.py
"""

import os
import re
import sys
from pathlib import Path
from typing import List, Dict, Tuple

# Colors for terminal output
class Colors:
    RED = '\033[91m'
    YELLOW = '\033[93m'
    GREEN = '\033[92m'
    BLUE = '\033[94m'
    END = '\033[0m'
    BOLD = '\033[1m'

class SecurityIssue:
    def __init__(self, severity, file_path, line_num, issue_type, description, code_snippet=""):
        self.severity = severity  # CRITICAL, HIGH, MEDIUM, LOW
        self.file_path = file_path
        self.line_num = line_num
        self.issue_type = issue_type
        self.description = description
        self.code_snippet = code_snippet

def print_header():
    print(f"{Colors.BLUE}{Colors.BOLD}")
    print("=" * 60)
    print("Robopety Security Audit")
    print("=" * 60)
    print(f"{Colors.END}")

def scan_sql_injection(file_path: str) -> List[SecurityIssue]:
    """Scan for potential SQL injection vulnerabilities"""
    issues = []
    
    with open(file_path, 'r', encoding='utf-8') as f:
        lines = f.readlines()
        
    for i, line in enumerate(lines, 1):
        # Check for f-string SQL queries
        if re.search(r'query\s*=\s*f["\'].*?(SELECT|INSERT|UPDATE|DELETE)', line, re.IGNORECASE):
            issues.append(SecurityIssue(
                "CRITICAL",
                file_path,
                i,
                "SQL Injection",
                "F-string used in SQL query - vulnerable to SQL injection",
                line.strip()
            ))
        
        # Check for string concatenation in SQL
        if re.search(r'(SELECT|INSERT|UPDATE|DELETE).*?\+.*?["\']', line, re.IGNORECASE):
            issues.append(SecurityIssue(
                "CRITICAL",
                file_path,
                i,
                "SQL Injection",
                "String concatenation in SQL query",
                line.strip()
            ))
        
        # Check for .format() in SQL
        if re.search(r'(SELECT|INSERT|UPDATE|DELETE).*?\.format\(', line, re.IGNORECASE):
            issues.append(SecurityIssue(
                "CRITICAL",
                file_path,
                i,
                "SQL Injection",
                ".format() used in SQL query - use parameterized queries",
                line.strip()
            ))
    
    return issues

def scan_hardcoded_secrets(file_path: str) -> List[SecurityIssue]:
    """Scan for hardcoded secrets and credentials"""
    issues = []
    
    with open(file_path, 'r', encoding='utf-8') as f:
        lines = f.readlines()
    
    for i, line in enumerate(lines, 1):
        # Skip comments and environment variable usage
        if line.strip().startswith('#') or 'environ.get' in line or 'os.getenv' in line:
            continue
        
        # Check for hardcoded passwords
        if re.search(r'password\s*=\s*["\'][^"\']+["\']', line, re.IGNORECASE):
            if 'placeholder' not in line.lower() and 'example' not in line.lower():
                issues.append(SecurityIssue(
                    "HIGH",
                    file_path,
                    i,
                    "Hardcoded Secret",
                    "Potential hardcoded password found",
                    line.strip()
                ))
        
        # Check for API keys
        if re.search(r'(api_key|apikey|secret_key)\s*=\s*["\'][^"\']{20,}["\']', line, re.IGNORECASE):
            issues.append(SecurityIssue(
                "HIGH",
                file_path,
                i,
                "Hardcoded Secret",
                "Potential hardcoded API key or secret",
                line.strip()
            ))
    
    return issues

def scan_debug_mode(file_path: str) -> List[SecurityIssue]:
    """Check for debug mode enabled in production"""
    issues = []
    
    with open(file_path, 'r', encoding='utf-8') as f:
        lines = f.readlines()
    
    for i, line in enumerate(lines, 1):
        if re.search(r'debug\s*=\s*True', line, re.IGNORECASE):
            issues.append(SecurityIssue(
                "MEDIUM",
                file_path,
                i,
                "Debug Mode",
                "Debug mode enabled - should be False in production",
                line.strip()
            ))
    
    return issues

def scan_missing_auth(file_path: str) -> List[SecurityIssue]:
    """Check for routes without authentication"""
    issues = []
    
    with open(file_path, 'r', encoding='utf-8') as f:
        content = f.read()
        lines = content.split('\n')
    
    # Find all @app.route decorators
    route_pattern = r'@app\.route\(["\']([^"\']+)["\']'
    routes = re.finditer(route_pattern, content)
    
    for match in routes:
        route_path = match.group(1)
        line_num = content[:match.start()].count('\n') + 1
        
        # Check if route has authentication decorator
        # Look at lines before the route
        context_start = max(0, line_num - 5)
        context_lines = lines[context_start:line_num]
        
        has_auth = any('@require_auth' in line or '@login_required' in line for line in context_lines)
        
        # Flag protected routes without auth
        if '/<' in route_path and 'login' not in route_path and 'signup' not in route_path:
            if not has_auth:
                issues.append(SecurityIssue(
                    "HIGH",
                    file_path,
                    line_num,
                    "Missing Authentication",
                    f"Route {route_path} may need authentication",
                    lines[line_num - 1] if line_num > 0 else ""
                ))
    
    return issues

def scan_input_validation(file_path: str) -> List[SecurityIssue]:
    """Check for missing input validation"""
    issues = []
    
    with open(file_path, 'r', encoding='utf-8') as f:
        lines = f.readlines()
    
    for i, line in enumerate(lines, 1):
        # Check for request.form.get without validation
        if 'request.form.get' in line or 'request.args.get' in line:
            # Simple heuristic: check if there's validation nearby
            context_start = max(0, i - 1)
            context_end = min(len(lines), i + 5)
            context = ''.join(lines[context_start:context_end])
            
            has_validation = any(keyword in context for keyword in ['if not', 'if len', 'validate', 'check'])
            
            if not has_validation and '@app.route' not in line:
                issues.append(SecurityIssue(
                    "MEDIUM",
                    file_path,
                    i,
                    "Input Validation",
                    "User input retrieved without obvious validation",
                    line.strip()
                ))
    
    return issues

def scan_csrf_protection(file_path: str) -> List[SecurityIssue]:
    """Check for CSRF protection"""
    issues = []
    
    with open(file_path, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # Check if Flask-WTF or CSRF protection is imported
    has_csrf = 'flask_wtf' in content.lower() or 'csrf' in content.lower()
    
    # Look for POST routes
    post_routes = re.findall(r'@app\.route.*methods.*POST', content, re.IGNORECASE)
    
    if post_routes and not has_csrf:
        issues.append(SecurityIssue(
            "MEDIUM",
            file_path,
            1,
            "CSRF Protection",
            "POST routes found but no CSRF protection detected",
            "Consider implementing Flask-WTF or Flask-SeaSurf"
        ))
    
    return issues

def scan_file(file_path: str) -> List[SecurityIssue]:
    """Run all security scans on a file"""
    all_issues = []
    
    if file_path.endswith('.py'):
        all_issues.extend(scan_sql_injection(file_path))
        all_issues.extend(scan_hardcoded_secrets(file_path))
        all_issues.extend(scan_debug_mode(file_path))
        all_issues.extend(scan_missing_auth(file_path))
        all_issues.extend(scan_input_validation(file_path))
        all_issues.extend(scan_csrf_protection(file_path))
    
    return all_issues

def scan_directory(directory: str = '.') -> List[SecurityIssue]:
    """Scan all Python files in directory"""
    all_issues = []
    
    python_files = list(Path(directory).rglob('*.py'))
    
    # Exclude virtual environments and cache
    python_files = [f for f in python_files if '__pycache__' not in str(f) and 'venv' not in str(f)]
    
    print(f"\n{Colors.BLUE}Scanning {len(python_files)} Python files...{Colors.END}\n")
    
    for file_path in python_files:
        try:
            issues = scan_file(str(file_path))
            all_issues.extend(issues)
        except Exception as e:
            print(f"{Colors.YELLOW}Warning: Could not scan {file_path}: {e}{Colors.END}")
    
    return all_issues

def print_issues(issues: List[SecurityIssue]):
    """Print all security issues grouped by severity"""
    
    severity_colors = {
        "CRITICAL": Colors.RED,
        "HIGH": Colors.RED,
        "MEDIUM": Colors.YELLOW,
        "LOW": Colors.YELLOW
    }
    
    # Group by severity
    by_severity = {"CRITICAL": [], "HIGH": [], "MEDIUM": [], "LOW": []}
    for issue in issues:
        if issue.severity in by_severity:
            by_severity[issue.severity].append(issue)
    
    # Print summary
    print(f"\n{Colors.BOLD}Security Audit Results{Colors.END}")
    print("=" * 60)
    print(f"Total Issues Found: {len(issues)}")
    print(f"  {Colors.RED}CRITICAL: {len(by_severity['CRITICAL'])}{Colors.END}")
    print(f"  {Colors.RED}HIGH: {len(by_severity['HIGH'])}{Colors.END}")
    print(f"  {Colors.YELLOW}MEDIUM: {len(by_severity['MEDIUM'])}{Colors.END}")
    print(f"  {Colors.YELLOW}LOW: {len(by_severity['LOW'])}{Colors.END}")
    print("=" * 60)
    
    # Print detailed issues
    for severity in ["CRITICAL", "HIGH", "MEDIUM", "LOW"]:
        if by_severity[severity]:
            color = severity_colors[severity]
            print(f"\n{color}{Colors.BOLD}[{severity}] Issues:{Colors.END}")
            print("-" * 60)
            
            for issue in by_severity[severity]:
                print(f"\n{color}• {issue.issue_type}{Colors.END}")
                print(f"  File: {issue.file_path}:{issue.line_num}")
                print(f"  Description: {issue.description}")
                if issue.code_snippet:
                    print(f"  Code: {issue.code_snippet}")

def generate_report(issues: List[SecurityIssue], output_file: str = "security_audit_report.txt"):
    """Generate a text report of security issues"""
    
    with open(output_file, 'w') as f:
        f.write("=" * 60 + "\n")
        f.write("Robopety Security Audit Report\n")
        f.write(f"Generated: {os.popen('date').read().strip()}\n")
        f.write("=" * 60 + "\n\n")
        
        # Summary
        by_severity = {"CRITICAL": [], "HIGH": [], "MEDIUM": [], "LOW": []}
        for issue in issues:
            if issue.severity in by_severity:
                by_severity[issue.severity].append(issue)
        
        f.write("SUMMARY\n")
        f.write("-" * 60 + "\n")
        f.write(f"Total Issues: {len(issues)}\n")
        f.write(f"  CRITICAL: {len(by_severity['CRITICAL'])}\n")
        f.write(f"  HIGH: {len(by_severity['HIGH'])}\n")
        f.write(f"  MEDIUM: {len(by_severity['MEDIUM'])}\n")
        f.write(f"  LOW: {len(by_severity['LOW'])}\n\n")
        
        # Detailed issues
        for severity in ["CRITICAL", "HIGH", "MEDIUM", "LOW"]:
            if by_severity[severity]:
                f.write(f"\n{'=' * 60}\n")
                f.write(f"[{severity}] Issues\n")
                f.write(f"{'=' * 60}\n\n")
                
                for i, issue in enumerate(by_severity[severity], 1):
                    f.write(f"{i}. {issue.issue_type}\n")
                    f.write(f"   Location: {issue.file_path}:{issue.line_num}\n")
                    f.write(f"   Description: {issue.description}\n")
                    if issue.code_snippet:
                        f.write(f"   Code: {issue.code_snippet}\n")
                    f.write("\n")
    
    print(f"\n{Colors.GREEN}Report saved to: {output_file}{Colors.END}")

def main():
    print_header()
    
    # Scan current directory
    issues = scan_directory('.')
    
    # Print results
    print_issues(issues)
    
    # Generate report
    generate_report(issues)
    
    # Exit code based on severity
    if any(issue.severity == "CRITICAL" for issue in issues):
        print(f"\n{Colors.RED}{Colors.BOLD}CRITICAL issues found! Fix immediately.{Colors.END}")
        sys.exit(1)
    elif any(issue.severity == "HIGH" for issue in issues):
        print(f"\n{Colors.YELLOW}HIGH severity issues found. Review and fix soon.{Colors.END}")
        sys.exit(0)
    else:
        print(f"\n{Colors.GREEN}No critical security issues found.{Colors.END}")
        sys.exit(0)

if __name__ == "__main__":
    main()



