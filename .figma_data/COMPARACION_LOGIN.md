# Comparación: Login Screen - Figma vs Flutter

## Dimensiones del Frame
- **Figma**: 393×852 ✅
- **Flutter ScreenUtil**: Configurado 393×852 ✅

## Textos en Figma
1. "Email"
2. "Escribe tu email"
3. "Contraseña"
4. "Escribe tu contraseña"
5. "¿Olvidaste tu contraseña?"

## Textos en Flutter
1. "Email" ✅
2. "Escribe tu email" ✅
3. "Contraseña" ✅
4. "Escribe tu contraseña" ✅
5. "¿Olvidaste tu contraseña?" ✅
6. "Iniciar sesión" (botón)
7. "¿Aún no tienes cuenta? Regístrate"
8. "© 2026 Quick Message Collection D2D..."

## Elementos en Figma
- Total: 7 elementos principales
  - 9 elementos TEXT
  - 4 elementos FRAME
  - 3 elementos INSTANCE
  - 1 elemento RECTANGLE

## Diferencias Detectadas

### 1. Logo
- **Flutter**: Usa `assets/images/logo.png` (269w × 179h)
- **Figma**: Necesito extraer dimensions exactas del logo desde metadata
- **Acción**: Verificar tamaño exacto en metadata

### 2. Espaciados
- **Flutter Actual**:
  - Logo: 30h top
  - Entre logo e inputs: 66h
  - Entre inputs: 15h
  - Después de botón: 45h
  - Antes de copyright: 148h
  - Después de copyright: 10h

- **Figma**: Necesito extraer spacings exactos
- **Acción**: Analizar absoluteBoundingBox de cada elemento

### 3. Botón "Iniciar sesión"
- **Flutter**: Usa GradientButton personalizado
- **Figma**: INSTANCE (componente reutilizable)
- **Acción**: Validar dimensiones del botón

### 4. Links adicionales
- **Flutter**: Incluye "¿Aún no tienes cuenta? Regístrate"
- **Figma**: Necesito verificar si existe en diseño
- **Acción**: Revisar metadata completa

## Próximos Pasos
1. ✅ Extraer coordenadas Y de cada elemento
2. ✅ Calcular spacings reales de Figma
3. ⏳ Comparar con implementación actual
4. ⏳ Ajustar discrepancias
5. ⏳ Validar colores y tipografías
