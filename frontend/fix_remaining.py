import os
import re

files_to_check = [
    "lib/features/appointments/presentation/new_appointment_screen.dart",
    "lib/features/members/presentation/members_list_screen.dart",
    "lib/features/members/presentation/new_member_screen.dart"
]

for file_path in files_to_check:
    if not os.path.exists(file_path):
        continue
    with open(file_path, "r") as f:
        content = f.read()

    # Add import if missing
    if "FlowAppBarTitle" in content and "flow_app_bar_title.dart" not in content:
        import_stmt = "import '../../../core/widgets/flow_app_bar_title.dart';"
        import_match = re.search(r"import 'package:flutter/material.dart';", content)
        if import_match:
            content = content[:import_match.end()] + f"\n{import_stmt}" + content[import_match.end():]
        else:
            content = f"{import_stmt}\n" + content

    if "members_list_screen.dart" in file_path:
        content = re.sub(
            r"title: Text\(\s*_getTitle\(\),\s*style: const TextStyle\(\s*color: Colors\.white,\s*fontSize: 18,\s*fontWeight: FontWeight\.bold,\s*\),\s*\),",
            r"title: FlowAppBarTitle(title: _getTitle(), icon: Icons.people_outline, gradientColors: const [Colors.purpleAccent, Colors.deepPurple]),",
            content,
            flags=re.DOTALL
        )
    
    if "new_member_screen.dart" in file_path:
        content = re.sub(
            r"title: Text\(\s*widget\.initialRole == 'barbeiro'\s*\?\s*'Novo Barbeiro'\s*:\s*widget\.initialRole == 'admin'\s*\?\s*'Novo Administrador'\s*:\s*'Novo Cliente',\s*style: const TextStyle\(color: Colors\.white, fontWeight: FontWeight\.bold\),\s*\),",
            r"title: FlowAppBarTitle(title: widget.initialRole == 'barbeiro' ? 'Novo Barbeiro' : widget.initialRole == 'admin' ? 'Novo Administrador' : 'Novo Cliente', icon: Icons.people_outline, gradientColors: const [Colors.purpleAccent, Colors.deepPurple]),",
            content,
            flags=re.DOTALL
        )

    with open(file_path, "w") as f:
        f.write(content)

print("Done")
