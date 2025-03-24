import os
from PIL import Image

def resize_images(directory, target_size=(128, 128)):
    """
    Resizes all PNG and GIF images in the given directory to the target size.

    Args:
        directory: The path to the directory containing the images.
        target_size: A tuple (width, height) representing the target size.
    """

    if not os.path.exists(directory):
        print(f"Error: Directory '{directory}' not found.")
        return

    for filename in os.listdir(directory):
        if filename.lower().endswith(('.png', '.gif')):
            filepath = os.path.join(directory, filename)

            try:
                img = Image.open(filepath)

                # Resize the image while maintaining aspect ratio
                original_width, original_height = img.size
                aspect_ratio = original_width / original_height

                if original_width > original_height:
                    new_width = target_size[0]
                    new_height = int(target_size[1] / aspect_ratio)
                else:
                    new_height = target_size[1]
                    new_width = int(target_size[0] * aspect_ratio)

                resized_img = img.resize((new_width, new_height), Image.Resampling.LANCZOS)

                # Create a 100x100 canvas and paste the resized image in the center
                new_img = Image.new("RGBA", target_size, (0, 0, 0, 0))  # Transparent background
                offset = ((target_size[0] - new_width) // 2, (target_size[1] - new_height) // 2)
                new_img.paste(resized_img, offset)

                new_img.save(filepath)  # Overwrite the original image
                print(f"Resized '{filename}' to {target_size}")

            except Exception as e:
                print(f"Error processing '{filename}': {e}")

# Example usage:
assets_directory = "assets"  # Replace with your assets directory
resize_images(assets_directory)
