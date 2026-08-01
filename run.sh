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

while true; do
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
                    cd frontend
                    ANDROID_DEV=$(flutter devices | grep -m 1 "android-arm" | awk -F'•' '{print $2}' | xargs)
                    if [ -n "$ANDROID_DEV" ]; then
                        flutter run -d "$ANDROID_DEV" -t lib/main_barber.dart || flutter run -d linux -t lib/main_barber.dart || flutter run -d chrome -t lib/main_barber.dart
                    else
                        flutter run -d linux -t lib/main_barber.dart || flutter run -d chrome -t lib/main_barber.dart
                    fi
                    break
                    ;;
                3)
                    echo -e "${GREEN}Iniciando Ambos (Convex e BarberFlow)...${NC}"
                    (cd backend && npx convex dev --env-file .env.barber) &
                    sleep 3
                    cd frontend
                    ANDROID_DEV=$(flutter devices | grep -m 1 "android-arm" | awk -F'•' '{print $2}' | xargs)
                    if [ -n "$ANDROID_DEV" ]; then
                        echo -e "${CYAN}Dispositivo Android detectado ($ANDROID_DEV). Iniciando...${NC}"
                        if ! flutter run -d "$ANDROID_DEV" -t lib/main_barber.dart; then
                            echo -e "${RED}Erro ao iniciar no Android. Tentando Linux Desktop...${NC}"
                            flutter run -d linux -t lib/main_barber.dart || flutter run -d chrome -t lib/main_barber.dart
                        fi
                    else
                        echo -e "${CYAN}Celular não encontrado. Tentando abrir versão Linux Desktop nativa...${NC}"
                        if ! flutter run -d linux -t lib/main_barber.dart; then
                            flutter run -d chrome -t lib/main_barber.dart
                        fi
                    fi
                    trap 'kill $(jobs -p) 2>/dev/null' EXIT
                    break
                    ;;
                4)
                    echo -e "${GREEN}Iniciando Frontend (Celular + Web) Simultâneos...${NC}"
                    cd frontend
                    ANDROID_DEV=$(flutter devices | grep -m 1 "android-arm" | awk -F'•' '{print $2}' | xargs)
                    if [ -n "$ANDROID_DEV" ]; then
                        flutter run -d chrome -t lib/main_barber.dart &
                        flutter run -d "$ANDROID_DEV" -t lib/main_barber.dart
                        trap 'kill $(jobs -p) 2>/dev/null' EXIT
                    else
                        echo -e "${RED}Celular não encontrado. Iniciando apenas no Chrome...${NC}"
                        flutter run -d chrome -t lib/main_barber.dart
                    fi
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
                    ;;
            esac
            ;;
            
        2)
            echo -e "\n${CYAN}=== GuardianTracker ===${NC}"
            echo -e "  ${YELLOW}[1]${NC} Iniciar Frontend"
            echo -e "  ${YELLOW}[0]${NC} Voltar"
            echo -e ""
            read -p "Digite a opção [0-1]: " CMD_OPTION
            
            case $CMD_OPTION in
                1)
                    echo -e "${GREEN}Iniciando Frontend (GuardianTracker)...${NC}"
                    cd frontend
                    ANDROID_DEV=$(flutter devices | grep -m 1 "android-arm" | awk -F'•' '{print $2}' | xargs)
                    if [ -n "$ANDROID_DEV" ]; then
                        flutter run -d "$ANDROID_DEV" -t lib/main_tracker.dart || flutter run -d linux -t lib/main_tracker.dart || flutter run -d chrome -t lib/main_tracker.dart
                    else
                        flutter run -d linux -t lib/main_tracker.dart || flutter run -d chrome -t lib/main_tracker.dart
                    fi
                    break
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    ;;
            esac
            ;;
            
        3)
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
                    cd frontend
                    ANDROID_DEV=$(flutter devices | grep -m 1 "android-arm" | awk -F'•' '{print $2}' | xargs)
                    if [ -n "$ANDROID_DEV" ]; then
                        flutter run -d "$ANDROID_DEV" -t lib/main_grillflow.dart || flutter run -d linux -t lib/main_grillflow.dart || flutter run -d chrome -t lib/main_grillflow.dart
                    else
                        flutter run -d linux -t lib/main_grillflow.dart || flutter run -d chrome -t lib/main_grillflow.dart
                    fi
                    break
                    ;;
                3)
                    echo -e "${GREEN}Iniciando Ambos (Convex e GrillFlow Web)...${NC}"
                    (cd backend && npx convex dev --env-file .env.grillflow) &
                    sleep 3
                    cd frontend
                    echo -e "${CYAN}Iniciando no Chrome...${NC}"
                    flutter run -d chrome -t lib/main_grillflow.dart
                    trap 'kill $(jobs -p) 2>/dev/null' EXIT
                    break
                    ;;
                0)
                    echo -e "Voltando..."
                    ;;
                *)
                    echo -e "${RED}Opção inválida.${NC}"
                    ;;
            esac
            ;;
            
        4)
            echo -e "${GREEN}Iniciando Página Next.js...${NC}"
            cd pagina && npm run dev
            break
            ;;
            
        5)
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
                    ;;
            esac
            ;;
            
        0)
            echo -e "Saindo..."
            exit 0
            ;;
            
        *)
            echo -e "${RED}Opção inválida.${NC}"
            ;;
    esac
done
