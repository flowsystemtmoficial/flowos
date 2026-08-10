import re

with open("run.sh", "r") as f:
    content = f.read()

# Fix GrillFlow
grillflow_old = """                5)
                    echo -e "${GREEN}Iniciando Build Web e Deploy do GrillFlow para Vercel...${NC}"
                    cd frontend && flutter build web -t lib/main_grillflow.dart --release
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/web. Iniciando deploy...${NC}"
                    cp vercel.json build/web/
                    if [ -d .vercel_grillflow ]; then cp -r .vercel_grillflow build/web/.vercel; fi
                    cd build/web && vercel --prod
                    cd ../.. && cp -r build/web/.vercel .vercel_grillflow
                    break
                    ;;"""

grillflow_new = """                5)
                    echo -e "${GREEN}Iniciando Build Web e Deploy do GrillFlow para Vercel...${NC}"
                    cd frontend && flutter build web -t lib/main_grillflow.dart --release
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/web. Iniciando deploy...${NC}"
                    cp vercel.json build/web/
                    if [ -d .vercel_grillflow ]; then 
                        mkdir -p build/web/.vercel
                        cp -a .vercel_grillflow/. build/web/.vercel/
                    fi
                    cd build/web && vercel --prod
                    cd ../..
                    mkdir -p .vercel_grillflow
                    cp -a build/web/.vercel/. .vercel_grillflow/ 2>/dev/null
                    break
                    ;;"""

content = content.replace(grillflow_old, grillflow_new)

# Fix FGA Group
admin_old = """                5)
                    echo -e "${GREEN}Iniciando Build Web e Deploy do FlowOS Admin para Vercel...${NC}"
                    cd frontend && flutter build web -t lib/main_admin.dart --release
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/web. Iniciando deploy...${NC}"
                    cp vercel.json build/web/
                    if [ -d .vercel_admin ]; then cp -r .vercel_admin build/web/.vercel; fi
                    cd build/web && vercel --prod
                    cd ../.. && cp -r build/web/.vercel .vercel_admin
                    break
                    ;;"""

admin_new = """                5)
                    echo -e "${GREEN}Iniciando Build Web e Deploy do FlowOS Admin para Vercel...${NC}"
                    cd frontend && flutter build web -t lib/main_admin.dart --release
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/web. Iniciando deploy...${NC}"
                    cp vercel.json build/web/
                    
                    if [ -d .vercel_admin ]; then 
                        mkdir -p build/web/.vercel
                        cp -a .vercel_admin/. build/web/.vercel/
                    else
                        echo -e "${YELLOW}>> ATENÇÃO: Configurando novo projeto na Vercel!${NC}"
                        echo -e "${YELLOW}>> Quando perguntar 'What's your project's name?', digite 'flowos-admin' (ou o nome desejado).${NC}"
                        # Ocultar o .git para evitar link automático ao gestaochef
                        mv ../.git ../.git_temp 2>/dev/null
                    fi
                    
                    cd build/web && vercel --prod
                    
                    if [ -d ../../../.git_temp ]; then
                        mv ../../../.git_temp ../../../.git 2>/dev/null
                    fi
                    
                    cd ../..
                    mkdir -p .vercel_admin
                    cp -a build/web/.vercel/. .vercel_admin/ 2>/dev/null
                    break
                    ;;"""

content = content.replace(admin_old, admin_new)

with open("run.sh", "w") as f:
    f.write(content)
