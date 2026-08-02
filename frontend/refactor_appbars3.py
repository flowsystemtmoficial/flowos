import os
import re

files_to_check = [
    "lib/features/appointments/presentation/appointments_screen.dart",
    "lib/features/appointments/presentation/new_appointment_screen.dart",
    "lib/features/finance/presentation/finance_screen.dart",
    "lib/features/grillflow/presentation/grill_product_details_screen.dart",
    "lib/features/members/presentation/members_directory_screen.dart",
    "lib/features/members/presentation/members_list_screen.dart",
    "lib/features/members/presentation/members_screen.dart",
    "lib/features/members/presentation/new_member_screen.dart",
    "lib/features/services/presentation/services_screen.dart"
]

def get_icon_and_colors(file_path):
    if "grillflow" in file_path:
        colors = "[Colors.orangeAccent, Colors.deepOrange]"
        if "employee" in file_path or "equipe" in file_path:
            icon = "Icons.people_outline"
        elif "item" in file_path or "menu" in file_path or "product" in file_path:
            icon = "Icons.restaurant_menu"
        elif "mesa" in file_path:
            icon = "Icons.table_restaurant"
        else:
            icon = "Icons.local_fire_department"
    else:
        colors = "[Colors.purpleAccent, Colors.deepPurple]"
        if "appointments" in file_path:
            icon = "Icons.calendar_today"
        elif "finance" in file_path:
            icon = "Icons.attach_money"
        elif "members" in file_path or "admin" in file_path or "barber" in file_path:
            icon = "Icons.people_outline"
        elif "services" in file_path:
            icon = "Icons.content_cut"
        elif "settings" in file_path or "profile" in file_path or "business" in file_path:
            icon = "Icons.settings"
        elif "notifications" in file_path:
            icon = "Icons.notifications"
        else:
            icon = "Icons.star"
    return icon, colors

for file_path in files_to_check:
    if not os.path.exists(file_path):
        continue
    with open(file_path, "r") as f:
        content = f.read()
    
    # We look for title: [const] Text( \s* ['"]Title['"] ... )
    match = re.search(r"title:\s*(?:const\s*)?Text\(\s*['\"]([^'\"]+)['\"][^\)]*\),", content, re.DOTALL)
    
    if "FlowAppBarTitle" in content or "title: Row" in content:
        continue
        
    if match:
        title_text = match.group(1)
        icon, colors = get_icon_and_colors(file_path)
        
        replacement = f"title: FlowAppBarTitle(title: '{title_text}', icon: {icon}, gradientColors: {colors}),"
        content = content[:match.start()] + replacement + content[match.end():]
        
        depth = len(file_path.split('/')) - 2
        rel_path = "../" * depth + "core/widgets/flow_app_bar_title.dart"
        import_stmt = f"import '{rel_path}';"
        
        if "flow_app_bar_title.dart" not in content:
            import_match = re.search(r"import 'package:flutter/material.dart';", content)
            if import_match:
                content = content[:import_match.end()] + f"\n{import_stmt}" + content[import_match.end():]
            else:
                content = f"{import_stmt}\n" + content
                
        with open(file_path, "w") as f:
            f.write(content)
        print(f"Updated {file_path}")
    else:
        print(f"Could not match title in {file_path}")

