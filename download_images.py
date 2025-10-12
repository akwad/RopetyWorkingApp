#!/usr/bin/env python3
"""
Download Pokemon sprites for the Robopety project.
Uses the PokeAPI to fetch Pokemon images.
"""

import requests
import os

# List of all robot names from the database
robot_names = [
    "azumarill",
    "alcremie",
    "armarouge",
    "blaziken",
    "blipbug",
    "bramblin",
    "breloom",
    "camerupt",
    "charmander",
    "cottonee",
    "croconaw",
    "donphan",
    "dragalge",
    "dwebble",
    "escavalier",
    "finizen",
    "gardevoir",
    "geodude",
    "groudon",
    "gulpin",
    "hippowdon",
    "igglybuff",
    "iron_thorns",
    "kilowattrel",
    "kricketot",
    "lampent",
    "latias",
    "latios",
    "leavanny",
    "linoone",
    "pichu",
    "pignite",
    "primarina",
    "psyduck",
    "revavroom",
    "rotom",
    "salazzle",
    "scream_tail",
    "seadra",
    "sewaddle",
    "shiinotic",
    "slaking",
    "staravia",
    "swanna",
    "totodile",
    "tynamo",
    "urshifu",
    "vanilluxe",
    "vivillon",
    "yveltal",
]

# Special Pokemon that need specific form names in PokeAPI
special_forms = {
    "urshifu": "urshifu-single-strike",  # Has multiple forms, use single-strike
    "iron_thorns": "iron-thorns",  # Paradox Pokemon
    "scream_tail": "scream-tail",  # Paradox Pokemon
}

# Create directory for images
os.makedirs("robot_images", exist_ok=True)

print("Downloading Pokemon sprites...")
downloaded = 0
skipped = 0
failed = 0

for name in robot_names:
    # Check if image already exists
    image_path = f"robot_images/{name}.png"
    if os.path.exists(image_path):
        print(f"⊘ Skipped {name}.png (already exists)")
        skipped += 1
        continue

    # Handle special cases (underscores, forms)
    if name in special_forms:
        api_name = special_forms[name]
    else:
        api_name = name.replace("_", "-")

    try:
        # Get Pokemon data from PokeAPI
        response = requests.get(f"https://pokeapi.co/api/v2/pokemon/{api_name}")

        if response.status_code == 200:
            data = response.json()
            # Get the official artwork or front default sprite
            image_url = data["sprites"]["other"]["official-artwork"]["front_default"]

            if not image_url:
                image_url = data["sprites"]["front_default"]

            if image_url:
                # Download the image
                img_response = requests.get(image_url)
                if img_response.status_code == 200:
                    with open(image_path, "wb") as f:
                        f.write(img_response.content)
                    print(f"✓ Downloaded {name}.png")
                    downloaded += 1
                else:
                    print(f"✗ Failed to download image for {name}")
                    failed += 1
            else:
                print(f"✗ No image URL found for {name}")
                failed += 1
        else:
            print(f"✗ Pokemon {name} not found (status: {response.status_code})")
            failed += 1

    except Exception as e:
        print(f"✗ Error downloading {name}: {str(e)}")
        failed += 1

# Summary
print("\n" + "=" * 60)
print(f"Download Summary:")
print(f"  ✓ Downloaded: {downloaded}")
print(f"  ⊘ Skipped (already exist): {skipped}")
print(f"  ✗ Failed: {failed}")
print(f"  Total: {downloaded + skipped}/{len(robot_names)}")
print("=" * 60)

if downloaded + skipped == len(robot_names):
    print("✓ All 50 Pokemon images are ready!")
elif failed > 0:
    print(f"⚠️  Warning: {failed} image(s) failed to download")
    print("Run the script again to retry failed downloads")

print("\nNext step: Upload to Google Cloud Storage")
