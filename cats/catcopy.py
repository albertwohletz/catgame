import os
import shutil

def create_cat_files(names, base_tres_path, base_tscn_path, output_dir):
    """
    Creates copies of base .tres and .tscn files, renames them, and replaces "CoolCat" with the new name.

    Args:
        names: A list of strings representing the cat names.
        base_tres_path: The path to the base .tres file.
        base_tscn_path: The path to the base .tscn file.
        output_dir: The directory where the new files should be created.
    """

    if not os.path.exists(output_dir):
        os.makedirs(output_dir)

    for name in names:
        new_tres_path = os.path.join(output_dir, f"{name}.tres")
        new_tscn_path = os.path.join(output_dir, f"{name}.tscn")

        try:
            shutil.copy2(base_tres_path, new_tres_path)
            shutil.copy2(base_tscn_path, new_tscn_path)

            # Replace "CoolCat" with the new name in the files
            replace_coolcat(new_tres_path, name.replace("_", "").capitalize())
            replace_coolcat(new_tscn_path, name.replace("_", "").capitalize())

            print(f"Created and modified {name}.tres and {name}.tscn")
        except FileNotFoundError as e:
            print(f"Error: {e}")
        except Exception as e:
            print(f"An unexpected error occurred: {e}")

def replace_coolcat(file_path, new_name):
    """
    Replaces "CoolCat" with the new name in the given file.

    Args:
        file_path: The path to the file to modify.
        new_name: The new name to replace "CoolCat" with.
    """
    try:
        with open(file_path, "r") as f:
            file_content = f.read()

        file_content = file_content.replace("CoolCat", new_name)

        with open(file_path, "w") as f:
            f.write(file_content)
    except Exception as e:
        print(f"Error modifying {file_path}: {e}")

# Example usage
names = ["cute_cat", "persian", "coffee_cat", "pirate_cat", "stonk_cat", "meowth.gif", "burglar_cat", "catjam.gif", "spy_cat", "amogus_cat", "police_cat", "angel_cat"]
base_tres_path = "base_cat.tres"
base_tscn_path = "base_cat.tscn"
output_dir = "cats"

create_cat_files(names, base_tres_path, base_tscn_path, output_dir)
