import os

frontend_lib = '/home/dass/Desktop/flowOS/frontend/lib'

replacements = {
    "Color(0xFF00FF66)": "Color(0xFF007788)",
    "FlowOS Admin": "FGA OS",
    "FLOW OS ADMIN": "FGA OS",
    "Flow OS Admin": "FGA OS",
    "FlowOS admin": "FGA OS",
    "flowos_admin": "fga_os",
    "FlowOS": "FGA OS" # Precisa tomar cuidado aqui, vou ser seletivo
}

def walk_and_replace(directory):
    for root, _, files in os.walk(directory):
        for file in files:
            if file.endswith('.dart'):
                filepath = os.path.join(root, file)
                with open(filepath, 'r') as f:
                    content = f.read()

                new_content = content
                # Cuidado com 'FlowOS' alterando nomes de classes.
                # Só alterar strings literais ou onde seguro.
                # Como é Flutter, o label em widgets
                new_content = new_content.replace('Color(0xFF00FF66)', 'Color(0xFF007788)')
                new_content = new_content.replace("'FlowOS Admin'", "'FGA OS'")
                new_content = new_content.replace('"FlowOS Admin"', '"FGA OS"')
                new_content = new_content.replace("'FLOW OS ADMIN'", "'FGA OS'")
                new_content = new_content.replace('"FLOW OS ADMIN"', '"FGA OS"')
                
                if new_content != content:
                    with open(filepath, 'w') as f:
                        f.write(new_content)
                    print(f"Updated {filepath}")

walk_and_replace(frontend_lib)
