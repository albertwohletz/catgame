import csv
import configparser
import os

def generate_cat_files(csv_filepath, base_scene_path, base_script_path, output_tres_dir="cat_data", output_tscn_dir="cat_scenes", tres_uid_prefix="uid://", tscn_uid_prefix="uid://", script_uid="uid://dak7klr482ix0"):
    """
    Generates .tres and .tscn files for Godot cats based on a CSV file,
    mimicking the provided .tres file structure.

    Args:
        csv_filepath (str): Path to the CSV file containing cat data.
        base_scene_path (str): Path to the base .tscn file for cats (e.g., a generic cat base).
        base_script_path (str): Path to the Cat GDScript (e.g., res://cat.gd).
        output_tres_dir (str): Directory to save the generated .tres files.
        output_tscn_dir (str): Directory to save the generated .tscn files.
        tres_uid_prefix (str): Prefix for the .tres UID.
        tscn_uid_prefix (str): Prefix for the .tscn UID.
        script_uid (str): UID of the Cat GDScript.
    """

    os.makedirs(output_tres_dir, exist_ok=True)
    os.makedirs(output_tscn_dir, exist_ok=True)

    with open(csv_filepath, 'r', newline='') as csvfile:
        reader = csv.DictReader(csvfile)
        for row in reader:
            cat_name = row.get('Name')
            image_link = row.get('ImageLink')
            cost = row.get('Cost')
            popularity = row.get('Popularity')
            cash = row.get('Cash')
            ability = row.get('Ability')

            if not cat_name:
                print(f"Skipping row with missing 'Name': {row}")
                continue

            safe_cat_name = cat_name.lower().replace(' ', '_')
            tres_filename = os.path.join(output_tres_dir, f"{safe_cat_name}.tres")
            tscn_filename = os.path.join(output_tscn_dir, f"{safe_cat_name}.tscn")
            cat_scene_filename_relative = f"res://cats/{safe_cat_name}.tscn" # Assuming a 'cats' subdirectory

            # Generate unique UIDs (you might want a more robust method for a real project)
            tres_uid = f"{tres_uid_prefix}{os.urandom(8).hex()}"
            tscn_uid = f"{tscn_uid_prefix}{os.urandom(8).hex()}"

            # --- Generate .tres file ---
            config = configparser.ConfigParser()
            config['gd_resource'] = {'type': 'Resource', 'script_class': 'Cat', 'load_steps': '3', 'format': '3', 'uid': tres_uid}
            config['ext_resource type="PackedScene"'] = {'uid': tscn_uid, 'path': f'"{cat_scene_filename_relative}"', 'id': '1_stofa'}
            config['ext_resource type="Script"'] = {'uid': f'"{script_uid}"', 'path': f'"{base_script_path}"', 'id': '2_poul4'}
            config['resource'] = {'resource_local_to_scene': 'true', 'script': 'ExtResource("2_poul4")',
                                  'name': f'"{cat_name}"', 'cost': cost, 'popularity': popularity,
                                  'cash': cash, 'trouble': '0',  # Assuming a default value for trouble
                                  'ability_description': f'"{ability}"', 'animated_sprite': 'ExtResource("1_stofa")',
                                  'targeted_ability': 'false', 'ability_used': 'false', 'ability_type': '1',
                                  'metadata/_custom_type_script': f'"{script_uid}"'}

            with open(tres_filename, 'w') as configfile:
                # Write with explicit formatting to match Godot's .tres
                configfile.write(f"[gd_resource type=\"Resource\" script_class=\"Cat\" load_steps=3 format=3 uid=\"{tres_uid}\"]\n\n")
                configfile.write(f"[ext_resource type=\"PackedScene\" uid=\"{tscn_uid}\" path=\"{cat_scene_filename_relative}\" id=\"1_stofa\"]\n")
                configfile.write(f"[ext_resource type=\"Script\" uid=\"{script_uid}\" path=\"{base_script_path}\" id=\"2_poul4\"]\n\n")
                configfile.write("[resource]\n")
                configfile.write(f"resource_local_to_scene = true\n")
                configfile.write(f"script = ExtResource(\"2_poul4\")\n")
                configfile.write(f"name = \"{cat_name}\"\n")
                configfile.write(f"cost = {cost}\n")
                configfile.write(f"popularity = {popularity}\n")
                configfile.write(f"cash = {cash}\n")
                configfile.write(f"trouble = 0\n")
                configfile.write(f"ability_description = \"{ability}\"\n")
                configfile.write(f"animated_sprite = ExtResource(\"1_stofa\")\n")
                configfile.write(f"targeted_ability = false\n")
                configfile.write(f"ability_used = false\n")
                configfile.write(f"ability_type = 1\n")
                configfile.write(f"metadata/_custom_type_script = \"{script_uid}\"\n")

            print(f"Generated: {tres_filename}")

            # --- Generate .tscn file ---
            with open(tscn_filename, 'w') as tscn_file:
                tscn_file.write(f"""
                [gd_scene load_steps=3 format=3 uid="uid://dodiqj0h6k77e"]

                [ext_resource type="Texture2D" uid="uid://bwsl2odxtcnml" path="res://sprites/cats/meow_missing.png" id="1_vdr40"]
                [node name="{cat_name}" type="AnimatedSprite2D"]
                sprite_frames = SubResource("SpriteFrames_qytl5")
""")
                print(f"Generated: {tscn_filename}")

if __name__ == "__main__":
    csv_file = 'cats.csv'
    base_script = '/Users/wohletz/catgame/cat.gd'

    # The base scene path is now for a *generic* cat structure,
    # the visual appearance is linked via ImageLink.
    # You might need a very basic base scene or you can directly
    # instantiate the visual scene.
    base_scene = "res://base_cat_structure.tscn" # You might not need this anymore

    output_tres = "cat_data"
    output_tscn = "cat_scenes"
    tres_uid = "uid://gen_tres_"
    tscn_uid = "uid://gen_tscn_"
    cat_script_uid = "uid://dak7klr482ix0" # Use the actual UID from your cat.gd

    generate_cat_files(csv_file, base_scene, base_script, output_tres, output_tscn, tres_uid, tscn_uid, cat_script_uid)

    print("\nCat .tres and .tscn files generated successfully!")
