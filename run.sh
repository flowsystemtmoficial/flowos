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

# Função para rodar app flutter no celular com fallback
run_flutter_app() {
    local target_file=$1
    cd frontend || return
    ANDROID_DEV=$(flutter devices | grep -m 1 "android-arm" | awk -F'•' '{print $2}' | xargs)
    if [ -n "$ANDROID_DEV" ]; then
        if ! flutter run -d "$ANDROID_DEV" -t "$target_file"; then
            echo -e "\n${RED}Erro no Mobile.${NC} ${YELLOW}Pressione [ENTER] para continuar para o Linux/Chrome ou [CTRL+C] para sair...${NC}"
            read
            flutter run -d linux -t "$target_file" || flutter run -d chrome -t "$target_file"
        fi
    else
        flutter run -d linux -t "$target_file" || flutter run -d chrome -t "$target_file"
    fi
    cd ..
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
    echo -e "  ${YELLOW}[1]${NC} BarberFlow (Barbearias)"
    echo -e "  ${YELLOW}[2]${NC} GuardianTracker (Rastreamento)"
    echo -e "  ${YELLOW}[3]${NC} GrillFlow (Churrascarias)"
    echo -e "  ${YELLOW}[4]${NC} Iniciar Página (Next.js)"
    echo -e "  ${YELLOW}[5]${NC} Gerar APK (Flutter)"
    echo -e "  ${YELLOW}[0]${NC} Sair"
    echo -e ""
    read -p "Digite a opção desejada [0-5]: " APP_OPTION

    case $APP_OPTION in
        1)
            clear
            echo -e "\n${CYAN}=== BarberFlow ===${NC}"
            echo -e "  ${YELLOW}[1]${NC} Iniciar Apenas Backend (Convex)"
            echo -e "  ${YELLOW}[2]${NC} Iniciar Apenas Frontend"
            echo -e "  ${YELLOW}[3]${NC} Iniciar Ambos (Backend + Frontend)"
            echo -e "  ${YELLOW}[4]${NC} Iniciar Frontend (Celular + Web Simultâneos)"
            echo -e "  ${YELLOW}[5]${NC} Fazer Build Web (Vercel)"
            echo -e "  ${YELLOW}[0]${NC} Voltar"
            echo -e ""
            read -p "Digite a opção [0-5]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Backend (Convex)...${NC}"
                    cd backend && npx convex dev --env-file .env.barber
                    break
                    ;;
                2)
                    echo -e "${GREEN}Iniciando Frontend (BarberFlow)...${NC}"
                    run_flutter_app "lib/main_barber.dart"
                    break
                    ;;
                3)
                    echo -e "${GREEN}Iniciando Ambos (Convex e BarberFlow)...${NC}"
                    (cd backend && npx convex dev --env-file .env.barber) &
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
                        flutter run -d "$ANDROID_DEV" -t lib/main_barber.dart
                    else
                        echo -e "${RED}Celular não encontrado. Iniciando apenas no Chrome...${NC}"
                        flutter run -d chrome -t lib/main_barber.dart
                    fi
                    cd ..
                    break
                    ;;
                5)
                    echo -e "${GREEN}Iniciando Build Web do BarberFlow para Vercel...${NC}"
                    cd frontend && flutter build web -t lib/main_barber.dart --web-renderer html --release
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
            echo -e "  ${YELLOW}[1]${NC} Iniciar Apenas Backend (Convex)"
            echo -e "  ${YELLOW}[2]${NC} Iniciar Apenas Frontend"
            echo -e "  ${YELLOW}[3]${NC} Iniciar Ambos (Backend + Frontend)"
            echo -e "  ${YELLOW}[4]${NC} Iniciar Servidor TCP"
            echo -e "  ${YELLOW}[0]${NC} Voltar"
            echo -e ""
            read -p "Digite a opção [0-4]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Backend (Convex)...${NC}"
                    cd backend && npx convex dev --env-file .env.tracker
                    break
                    ;;
                2)
                    echo -e "${GREEN}Iniciando Frontend (GuardianTracker)...${NC}"
                    run_flutter_app "lib/main_tracker.dart"
                    break
                    ;;
                3)
                    echo -e "${GREEN}Iniciando Ambos (Convex e GuardianTracker)...${NC}"
                    (cd backend && npx convex dev --env-file .env.tracker) &
                    sleep 3
                    run_flutter_app "lib/main_tracker.dart"
                    break
                    ;;
                4)
                    echo -e "${GREEN}Iniciando Servidor TCP...${NC}"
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
            echo -e "  ${YELLOW}[1]${NC} Iniciar Apenas Backend (Convex)"
            echo -e "  ${YELLOW}[2]${NC} Iniciar Apenas Frontend"
            echo -e "  ${YELLOW}[3]${NC} Iniciar Ambos (Backend + Frontend Web)"
            echo -e "  ${YELLOW}[0]${NC} Voltar"
            echo -e ""
            read -p "Digite a opção [0-3]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Backend (Convex)...${NC}"
                    cd backend && npx convex dev --env-file .env.grillflow
                    break
                    ;;
                2)
                    echo -e "${GREEN}Iniciando Frontend (GrillFlow)...${NC}"
                    run_flutter_app "lib/main_grillflow.dart"
                    break
                    ;;
                3)
                    echo -e "${GREEN}Iniciando Ambos (Convex e GrillFlow Web)...${NC}"
                    (cd backend && npx convex dev --env-file .env.grillflow) &
                    sleep 3
                    cd frontend || break
                    echo -e "${CYAN}Iniciando no Chrome...${NC}"
                    flutter run -d chrome -t lib/main_grillflow.dart
                    cd ..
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
            echo -e "${GREEN}Iniciando Página Next.js...${NC}"
            cd pagina && npm run dev
            break
            ;;
            
        5)
            clear
            echo -e "\n${CYAN}=== Gerar APK ===${NC}"
            echo -e "  ${YELLOW}[1]${NC} BarberFlow"
            echo -e "  ${YELLOW}[2]${NC} GuardianTracker"
            echo -e "  ${YELLOW}[3]${NC} GrillFlow"
            echo -e "  ${YELLOW}[0]${NC} Voltar"
            echo -e ""
            read -p "Qual app deseja gerar o APK? [0-3]: " APK_OPTION
            case $APK_OPTION in
                1)
                    echo -e "${GREEN}Gerando APK do BarberFlow...${NC}"
                    cd frontend && flutter build apk -t lib/main_barber.dart
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/app/outputs/flutter-apk/${NC}"
                    break
                    ;;
                2)
                    echo -e "${GREEN}Gerando APK do GuardianTracker...${NC}"
                    cd frontend && flutter build apk -t lib/main_tracker.dart
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/app/outputs/flutter-apk/${NC}"
                    break
                    ;;
                3)
                    echo -e "${GREEN}Gerando APK do GrillFlow...${NC}"
                    cd frontend && flutter build apk -t lib/main_grillflow.dart
                    echo -e "${CYAN}Build concluído na pasta: frontend/build/app/outputs/flutter-apk/${NC}"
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
