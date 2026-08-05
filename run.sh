#!/bin/bash

# ==========================================
# 🚀 FlowOS - CLI de Inicialização Rápida
# ==========================================

# Garante que o script rode sempre na pasta correta
cd "$(dirname "$0")"

# Carrega o NVM para garantir que o npx e node sejam encontrados no shell script
if [ -s "$HOME/.nvm/nvm.sh" ]; then
  source "$HOME/.nvm/nvm.sh"
fi

# Adiciona o Flutter ao PATH garantindo que seja encontrado caso o script seja aberto com duplo clique
export PATH="$PATH:$HOME/flutter/bin"

GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Limpa processos em background (ex: Backend Convex)
cleanup_jobs() {
    # Suprime mensagens de erro caso não haja jobs
    kill $(jobs -p) 2>/dev/null
}

# Configura o gatilho para limpar jobs quando o script de fato sair
trap cleanup_jobs EXIT

# Função interativa para o backend do Convex
run_convex_backend() {
    while true; do
        echo -e "${GREEN}Iniciando Backend Local (TCP + API Emulada) com PostgreSQL...${NC}"
        
        # Habilita a captura do SIGINT para não fechar o script principal
        trap ':' SIGINT
        
        (cd servidor && npm run dev)
        
        # Remove a captura para que Ctrl+C volte a fechar se tiver nos menus
        trap - SIGINT
        
        echo -e "\n${CYAN}Backend parado.${NC}"
        echo -e "  ${YELLOW}[1]${NC} Voltar ao Menu Principal"
        echo -e "  ${YELLOW}[2]${NC} Reiniciar Backend"
        echo -e "  ${YELLOW}[0]${NC} Sair do Script"
        echo -e ""
        
        local POST_ACT
        read -p "Digite a opção [0-2]: " POST_ACT
        
        case "$POST_ACT" in
            2)
                continue
                ;;
            0)
                exit 0
                ;;
            *)
                echo -e "Voltando ao menu principal..."
                break
                ;;
        esac
    done
}

# Função para rodar app flutter perguntando qual plataforma usar
run_flutter_app() {
    local target_file=$1
    local flavor_arg=""
    if [[ "$target_file" == *"grillflow"* ]]; then flavor_arg="--flavor grillflow"; fi
    if [[ "$target_file" == *"barber"* ]]; then flavor_arg="--flavor barberflow"; fi
    if [[ "$target_file" == *"tracker"* ]]; then flavor_arg="--flavor tracker"; fi
    if [[ "$target_file" == *"admin"* ]]; then flavor_arg="--flavor admin"; fi

    cd frontend || return
    
    echo -e "\n${CYAN}Onde deseja rodar o Frontend?${NC}"
    echo -e "  ${YELLOW}[1]${NC} Mobile (Android)"
    echo -e "  ${YELLOW}[2]${NC} Web (Chrome)"
    echo -e "  ${YELLOW}[3]${NC} Desktop (Linux App)"
    echo -e "  ${YELLOW}[0]${NC} Cancelar"
    echo -e ""
    read -p "Digite a opção [0-3]: " DEVICE_OPT
    
    case $DEVICE_OPT in
        1)
            echo -e "${GREEN}Iniciando no Mobile...${NC}"
            ANDROID_DEV=$(flutter devices | grep -m 1 "android-arm" | awk -F'•' '{print $2}' | xargs)
            if [ -n "$ANDROID_DEV" ]; then
                flutter run $flavor_arg -d "$ANDROID_DEV" -t "$target_file"
            else
                echo -e "${RED}Nenhum dispositivo Android encontrado.${NC}"
                echo -e "${YELLOW}Iniciando no Chrome como fallback...${NC}"
                flutter run -d chrome -t "$target_file"
            fi
            ;;
        2)
            echo -e "${GREEN}Iniciando na Web (Chrome)...${NC}"
            flutter run -d chrome -t "$target_file"
            ;;
        3)
            echo -e "${GREEN}Iniciando no Desktop (Linux)...${NC}"
            flutter run -d linux -t "$target_file"
            ;;
        0)
            echo -e "Execução do Frontend cancelada."
            ;;
        *)
            echo -e "${RED}Opção inválida.${NC}"
            ;;
    esac
    cd ..
}

# Move o APK gerado para a Área de Trabalho do Usuário com nome amigável
move_apk_to_desktop() {
    local app_name=$1
    local dest_dir="$HOME/Desktop"
    local output_dir="frontend/build/app/outputs/flutter-apk"
    
    mkdir -p "$dest_dir"
    
    if [ -f "$output_dir/app-release.apk" ]; then
        mv "$output_dir/app-release.apk" "$dest_dir/${app_name}.apk"
        echo -e "${GREEN}APK renomeado e movido: ${dest_dir}/${app_name}.apk${NC}"
    elif [ -f "$output_dir/app-debug.apk" ]; then
        mv "$output_dir/app-debug.apk" "$dest_dir/${app_name}.apk"
        echo -e "${GREEN}APK renomeado e movido: ${dest_dir}/${app_name}.apk${NC}"
    else
        local found_apk=$(find "$output_dir" -maxdepth 1 -name "*.apk" | head -n 1)
        if [ -n "$found_apk" ]; then
            mv "$found_apk" "$dest_dir/${app_name}.apk"
            echo -e "${GREEN}APK renomeado e movido: ${dest_dir}/${app_name}.apk${NC}"
        else
            echo -e "${RED}Erro: Arquivo APK não encontrado na pasta de build.${NC}"
        fi
    fi
}

while true; do
    clear
    echo -e "${CYAN}"
    echo '    ________               ____  _____'
    echo '   / ____/ /___ _      __ / __ \/ ___/'
    echo '  / /_  / / __ \ | /| / // / / /\__ \ '
    echo ' / __/ / / /_/ / |/ |/ // /_/ /___/ / '
    echo '/_/   /_/\____/|__/|__/ \____//____/  '
    echo -e "${NC}"
    echo -e "${CYAN}==========================================${NC}"
    echo -e "${CYAN}   🚀 Bem-vindo ao FlowOS CLI Runner      ${NC}"
    echo -e "${CYAN}==========================================${NC}"
    echo -e "Selecione o Aplicativo que deseja rodar:"
    echo -e ""
    echo -e "  ${YELLOW}[1]${NC} BarberFlow"
    echo -e "  ${YELLOW}[2]${NC} GuardianTracker"
    echo -e "  ${YELLOW}[3]${NC} GrillFlow"
    echo -e "  ${YELLOW}[4]${NC} FGA Group"
    echo -e "  ${YELLOW}[5]${NC} Iniciar Página (Next.js)"
    echo -e "  ${YELLOW}[6]${NC} Gerar APK (Flutter)"
    echo -e "  ${YELLOW}[7]${NC} Enviar alterações para VPS (Deploy Servidor)"
    echo -e "  ${YELLOW}[0]${NC} Sair"
    echo -e ""
    read -p "Digite a opção desejada [0-7]: " APP_OPTION

    case $APP_OPTION in
        1)
            clear
            echo -e "\n${CYAN}=== BarberFlow ===${NC}"
            echo -e "  ${YELLOW}[1]${NC} Iniciar Apenas Backend Local (PostgreSQL)"
            echo -e "  ${YELLOW}[2]${NC} Iniciar Apenas Frontend"
            echo -e "  ${YELLOW}[3]${NC} Iniciar Ambos (Backend + Frontend)"
            echo -e "  ${YELLOW}[4]${NC} Iniciar Frontend (Celular + Web Simultâneos)"
            echo -e "  ${YELLOW}[5]${NC} Fazer Build Web (Vercel)"
            echo -e "  ${YELLOW}[0]${NC} Voltar"
            echo -e ""
            read -p "Digite a opção [0-5]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Backend Local (PostgreSQL)...${NC}"
                    run_convex_backend
                    ;;
                2)
                    echo -e "${GREEN}Iniciando Frontend (BarberFlow)...${NC}"
                    run_flutter_app "lib/main_barber.dart"
                    break
                    ;;
                3)
                    echo -e "${GREEN}Iniciando Ambos (Backend + BarberFlow)...${NC}"
                    (cd servidor && npm run dev) &
                    sleep 3
                    run_flutter_app "lib/main_barber.dart"
                    break
                    ;;
                4)
                    echo -e "${GREEN}Iniciando Frontend (Celular + Web) Simultâneos...${NC}"
                    cd frontend || break
                    ANDROID_DEV=$(flutter devices | grep -m 1 "android-arm" | awk -F'•' '{print $2}' | xargs)
                    if [ -n "$ANDROID_DEV" ]; then
                        flutter run -d chrome -t lib/main_barber.dart &
                        flutter run --flavor barberflow -d "$ANDROID_DEV" -t lib/main_barber.dart
                    else
                        echo -e "${RED}Celular não encontrado. Iniciando apenas no Chrome...${NC}"
                        flutter run -d chrome -t lib/main_barber.dart
                    fi
                    cd ..
                    break
                    ;;
                5)
                    echo -e "${GREEN}Iniciando Build Web do BarberFlow para Vercel...${NC}"
                    cd frontend && flutter build web -t lib/main_barber.dart --release
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/web${NC}"
                    break
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;
            
        2)
            clear
            echo -e "\n${CYAN}=== GuardianTracker ===${NC}"
            echo -e "  ${YELLOW}[1]${NC} Iniciar Apenas Backend Local (PostgreSQL)"
            echo -e "  ${YELLOW}[2]${NC} Iniciar Apenas Frontend"
            echo -e "  ${YELLOW}[3]${NC} Iniciar Ambos (Backend + Frontend)"
            echo -e "  ${YELLOW}[4]${NC} Iniciar Simulador J16"
            echo -e "  ${YELLOW}[0]${NC} Voltar"
            echo -e ""
            read -p "Digite a opção [0-4]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Backend Local (PostgreSQL)...${NC}"
                    run_convex_backend
                    ;;
                2)
                    echo -e "${GREEN}Iniciando Frontend (GuardianTracker)...${NC}"
                    run_flutter_app "lib/main_tracker.dart"
                    break
                    ;;
                3)
                    echo -e "${GREEN}Iniciando Ambos (Backend + GuardianTracker)...${NC}"
                    (cd servidor && npm run dev) &
                    sleep 3
                    run_flutter_app "lib/main_tracker.dart"
                    break
                    ;;
                4)
                    echo -e "${GREEN}Iniciando Simulador J16 (Motos)...${NC}"
                    cd servidor && node simulador_j16.js
                    break
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;
            
        3)
            clear
            echo -e "\n${CYAN}=== GrillFlow ===${NC}"
            echo -e "  ${YELLOW}[1]${NC} Iniciar Apenas Backend Local (PostgreSQL)"
            echo -e "  ${YELLOW}[2]${NC} Iniciar Apenas Frontend"
            echo -e "  ${YELLOW}[3]${NC} Iniciar Ambos (Backend + Frontend)"
            echo -e "  ${YELLOW}[4]${NC} Fazer Build Web (Vercel)"
            echo -e "  ${YELLOW}[5]${NC} Fazer Build Web e Enviar para Vercel"
            echo -e "  ${YELLOW}[0]${NC} Voltar"
            echo -e ""
            read -p "Digite a opção [0-5]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Backend Local (PostgreSQL)...${NC}"
                    run_convex_backend
                    ;;
                2)
                    echo -e "${GREEN}Iniciando Frontend (GrillFlow)...${NC}"
                    run_flutter_app "lib/main_grillflow.dart"
                    break
                    ;;
                3)
                    echo -e "${GREEN}Iniciando Ambos (Backend + GrillFlow)...${NC}"
                    (cd servidor && npm run dev) &
                    sleep 3
                    run_flutter_app "lib/main_grillflow.dart"
                    break
                    ;;
                4)
                    echo -e "${GREEN}Iniciando Build Web do GrillFlow para Vercel...${NC}"
                    cd frontend && flutter build web -t lib/main_grillflow.dart --release
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/web${NC}"
                    break
                    ;;
                5)
                    echo -e "${GREEN}Iniciando Build Web e Deploy do GrillFlow para Vercel...${NC}"
                    cd frontend && flutter build web -t lib/main_grillflow.dart --release
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/web. Iniciando deploy...${NC}"
                    cp vercel.json build/web/
                    cd build/web && vercel --prod
                    break
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;
            
        4)
            clear
            echo -e "\n${CYAN}=== FGA GROUP ===${NC}"
            echo -e "  ${YELLOW}[1]${NC} Iniciar Apenas Backend Local (PostgreSQL)"
            echo -e "  ${YELLOW}[2]${NC} Iniciar Apenas Frontend"
            echo -e "  ${YELLOW}[3]${NC} Iniciar Ambos"
            echo -e "  ${YELLOW}[4]${NC} Fazer Build Web (Vercel)"
            echo -e "  ${YELLOW}[5]${NC} Fazer Build Web e Enviar para Vercel"
            echo -e "  ${YELLOW}[0]${NC} Voltar"
            echo -e ""
            read -p "Digite a opção [0-5]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Backend Local (PostgreSQL)...${NC}"
                    run_convex_backend
                    ;;
                2)
                    echo -e "${GREEN}Iniciando Frontend (FlowOS Admin)...${NC}"
                    run_flutter_app "lib/main_admin.dart"
                    break
                    ;;
                3)
                    echo -e "${GREEN}Iniciando Ambos (Backend + Admin)...${NC}"
                    (cd servidor && npm run dev) &
                    sleep 3
                    run_flutter_app "lib/main_admin.dart"
                    break
                    ;;
                4)
                    echo -e "${GREEN}Iniciando Build Web do FlowOS Admin para Vercel...${NC}"
                    cd frontend && flutter build web -t lib/main_admin.dart --release
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/web${NC}"
                    break
                    ;;
                5)
                    echo -e "${GREEN}Iniciando Build Web e Deploy do FlowOS Admin para Vercel...${NC}"
                    cd frontend && flutter build web -t lib/main_admin.dart --release
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/web. Iniciando deploy...${NC}"
                    cp vercel.json build/web/
                    cd build/web && vercel --prod
                    break
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;
            
        5)
            clear
            echo -e "${GREEN}Iniciando Página Next.js...${NC}"
            cd pagina && npm run dev
            break
            ;;
            
        6)
            clear
            echo -e "\n${CYAN}=== Gerar APK ===${NC}"
            echo -e "  ${YELLOW}[1]${NC} BarberFlow"
            echo -e "  ${YELLOW}[2]${NC} GuardianTracker"
            echo -e "  ${YELLOW}[3]${NC} GrillFlow"
            echo -e "  ${YELLOW}[4]${NC} FGA Group"
            echo -e "  ${YELLOW}[0]${NC} Voltar"
            echo -e ""
            read -p "Qual app deseja gerar o APK? [0-4]: " APK_OPTION
            case $APK_OPTION in
                1)
                    echo -e "${GREEN}Gerando APK do BarberFlow...${NC}"
                    (cd frontend && flutter build apk --flavor barberflow -t lib/main_barber.dart)
                    move_apk_to_desktop "BarberFlow"
                    echo -e ""
                    read -p "Pressione [Enter] para voltar ao menu..."
                    ;;
                2)
                    echo -e "${GREEN}Gerando APK do GuardianTracker...${NC}"
                    (cd frontend && flutter build apk --flavor tracker -t lib/main_tracker.dart)
                    move_apk_to_desktop "GuardianTracker"
                    echo -e ""
                    read -p "Pressione [Enter] para voltar ao menu..."
                    ;;
                3)
                    echo -e "${GREEN}Gerando APK do GrillFlow...${NC}"
                    (cd frontend && flutter build apk --flavor grillflow -t lib/main_grillflow.dart)
                    move_apk_to_desktop "GrillFlow"
                    echo -e ""
                    read -p "Pressione [Enter] para voltar ao menu..."
                    ;;
                4)
                    echo -e "${GREEN}Gerando APK do FGA Group...${NC}"
                    (cd frontend && flutter build apk --flavor admin -t lib/main_admin.dart)
                    move_apk_to_desktop "FGA_Group"
                    echo -e ""
                    read -p "Pressione [Enter] para voltar ao menu..."
                    ;;

                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    sleep 1
                    ;;
            esac
            ;;
            
        7)
            clear
            echo -e "\n${CYAN}=== Deploy Servidor VPS ===${NC}"
            echo -e "${GREEN}Iniciando deploy do servidor para a VPS...${NC}"
            cd servidor && bash deploy_vps.sh
            cd ..
            echo -e ""
            read -p "Pressione [Enter] para voltar ao menu..."
            ;;
            
        0)
            echo -e "Saindo..."
            cleanup_jobs
            exit 0
            ;;
            
        *)
            echo -e "${RED}Opção inválida.${NC}"
            sleep 1
            ;;
    esac
done

# Pausa para que o terminal não feche imediatamente em caso de erro
echo -e "\n${YELLOW}O aplicativo foi encerrado ou encontrou um erro.${NC}"
read -p "Deseja voltar ao menu principal? (S/n): " RESTART_OPT

if [[ "$RESTART_OPT" == "n" || "$RESTART_OPT" == "N" ]]; then
    echo -e "Fechando o terminal..."
    cleanup_jobs
    exit 0
else
    echo -e "Reiniciando..."
    cleanup_jobs
    exec "$0"
fi
