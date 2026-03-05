#!/bin/bash

# ===============================
# Quick Message - Deploy Script
# ===============================
# Este script facilita el deployment de Cloud Functions a Firebase
#
# Uso:
#   ./deploy_functions.sh          # Deploy todo
#   ./deploy_functions.sh email    # Solo función de email
#   ./deploy_functions.sh password # Solo función de password
#   ./deploy_functions.sh test     # Probar localmente

set -e  # Salir si hay error

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ===============================
# Funciones auxiliares
# ===============================

print_header() {
    echo -e "${BLUE}"
    echo "===================================="
    echo "$1"
    echo "===================================="
    echo -e "${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

# ===============================
# Verificar prerequisitos
# ===============================

check_prerequisites() {
    print_header "Verificando prerequisitos"
    
    # Verificar Firebase CLI
    if ! command -v firebase &> /dev/null; then
        print_error "Firebase CLI no está instalado"
        echo "Instálalo con: bun install -g firebase-tools"
        exit 1
    fi
    print_success "Firebase CLI instalado"
    
    # Verificar Node.js
    if ! command -v node &> /dev/null; then
        print_error "Node.js no está instalado"
        echo "Instálalo con: bun install -g node"
        exit 1
    fi
    print_success "Node.js $(node --version) instalado"
    
    # Verificar directorio functions
    if [ ! -d "functions" ]; then
        print_warning "Directorio 'functions' no existe"
        print_info "¿Quieres inicializar Firebase Functions? (y/n)"
        read -r response
        if [[ "$response" =~ ^([yY][eE][sS]|[yY])$ ]]; then
            firebase init functions
        else
            exit 1
        fi
    fi
    print_success "Directorio functions existe"
    
    # Verificar login de Firebase
    if ! firebase projects:list &> /dev/null; then
        print_warning "No has iniciado sesión en Firebase"
        firebase login
    fi
    print_success "Sesión de Firebase activa"
    
    # Mostrar proyecto actual
    PROJECT=$(firebase use | grep "Active Project" | awk '{print $3}' || echo "Ninguno")
    print_info "Proyecto activo: $PROJECT"
}

# ===============================
# Verificar configuración
# ===============================

check_configuration() {
    print_header "Verificando configuración"
    
    # Verificar variables de entorno
    firebase functions:config:get > /dev/null 2>&1
    
    if firebase functions:config:get email.user &> /dev/null; then
        print_success "Email configurado"
    else
        print_warning "Email no configurado"
        print_info "Configúralo con:"
        echo "  firebase functions:config:set email.user=\"tu-email@gmail.com\""
        echo "  firebase functions:config:set email.password=\"tu-app-password\""
    fi
}

# ===============================
# Instalar dependencias
# ===============================

install_dependencies() {
    print_header "Instalando dependencias"
    
    cd functions
    
    if [ ! -d "node_modules" ]; then
        print_info "Instalando dependencias por primera vez..."
        npm install
    else
        print_info "Actualizando dependencias..."
        npm update
    fi
    
    print_success "Dependencias instaladas"
    cd ..
}

# ===============================
# Probar localmente
# ===============================

test_locally() {
    print_header "Probando funciones localmente"
    
    print_info "Iniciando emuladores de Firebase..."
    print_warning "Presiona Ctrl+C para detener"
    
    cd functions
    npm run serve
    cd ..
}

# ===============================
# Deploy funciones
# ===============================

deploy_all() {
    print_header "Deployando todas las funciones"
    
    firebase deploy --only functions
    
    print_success "¡Deploy completado!"
    print_info "Ver logs con: firebase functions:log"
}

deploy_email() {
    print_header "Deployando función de email"
    
    firebase deploy --only functions:sendVerificationCode
    
    print_success "¡Función de email deployada!"
}

deploy_password() {
    print_header "Deployando función de cambio de contraseña"
    
    firebase deploy --only functions:resetPassword
    
    print_success "¡Función de password deployada!"
}

deploy_cleanup() {
    print_header "Deployando función de limpieza"
    
    firebase deploy --only functions:scheduledCleanup,functions:cleanupExpiredCodes
    
    print_success "¡Funciones de limpieza deployadas!"
}

# ===============================
# Ver logs
# ===============================

view_logs() {
    print_header "Logs de Cloud Functions"
    
    print_info "Presiona Ctrl+C para detener"
    firebase functions:log
}

# ===============================
# Menú principal
# ===============================

show_menu() {
    print_header "Quick Message - Deploy Functions"
    
    echo "Selecciona una opción:"
    echo ""
    echo "  1) Deploy TODAS las funciones"
    echo "  2) Deploy solo función de email"
    echo "  3) Deploy solo función de password"
    echo "  4) Deploy funciones de limpieza"
    echo "  5) Probar localmente"
    echo "  6) Ver logs en tiempo real"
    echo "  7) Ver configuración"
    echo "  8) Salir"
    echo ""
    echo -n "Opción: "
    read -r option
    
    case $option in
        1)
            check_prerequisites
            check_configuration
            install_dependencies
            deploy_all
            ;;
        2)
            check_prerequisites
            check_configuration
            install_dependencies
            deploy_email
            ;;
        3)
            check_prerequisites
            check_configuration
            install_dependencies
            deploy_password
            ;;
        4)
            check_prerequisites
            check_configuration
            install_dependencies
            deploy_cleanup
            ;;
        5)
            check_prerequisites
            install_dependencies
            test_locally
            ;;
        6)
            check_prerequisites
            view_logs
            ;;
        7)
            check_prerequisites
            check_configuration
            firebase functions:config:get
            ;;
        8)
            print_info "¡Hasta luego!"
            exit 0
            ;;
        *)
            print_error "Opción inválida"
            exit 1
            ;;
    esac
}

# ===============================
# Punto de entrada
# ===============================

main() {
    # Si no hay argumentos, mostrar menú
    if [ $# -eq 0 ]; then
        show_menu
        exit 0
    fi
    
    # Procesar argumentos
    case $1 in
        all)
            check_prerequisites
            check_configuration
            install_dependencies
            deploy_all
            ;;
        email)
            check_prerequisites
            check_configuration
            install_dependencies
            deploy_email
            ;;
        password)
            check_prerequisites
            check_configuration
            install_dependencies
            deploy_password
            ;;
        cleanup)
            check_prerequisites
            check_configuration
            install_dependencies
            deploy_cleanup
            ;;
        test)
            check_prerequisites
            install_dependencies
            test_locally
            ;;
        logs)
            check_prerequisites
            view_logs
            ;;
        config)
            check_prerequisites
            check_configuration
            firebase functions:config:get
            ;;
        help)
            echo "Uso: $0 [comando]"
            echo ""
            echo "Comandos:"
            echo "  all       - Deploy todas las funciones"
            echo "  email     - Deploy solo función de email"
            echo "  password  - Deploy solo función de password"
            echo "  cleanup   - Deploy funciones de limpieza"
            echo "  test      - Probar localmente con emulador"
            echo "  logs      - Ver logs en tiempo real"
            echo "  config    - Ver configuración actual"
            echo "  help      - Mostrar esta ayuda"
            echo ""
            echo "Sin argumentos se muestra el menú interactivo"
            ;;
        *)
            print_error "Comando desconocido: $1"
            echo "Usa '$0 help' para ver comandos disponibles"
            exit 1
            ;;
    esac
}

# Ejecutar script
main "$@"
