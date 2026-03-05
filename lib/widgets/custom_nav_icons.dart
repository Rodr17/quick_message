import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Clase para renderizar los íconos de navegación descargados desde Iconify
class CustomNavIcons {
  /// Ícono de Mapa (rivet-icons:map-pin-solid)
  static Widget mapPin({required Color color, required double size}) {
    return SvgPicture.asset(
      'assets/icons/nav/map-pin-solid.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }

  /// Ícono de Grupos/Deudor (material-symbols:groups)
  static Widget groups({required Color color, required double size}) {
    return SvgPicture.asset(
      'assets/icons/nav/groups.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }

  /// Ícono de Perfil (material-symbols:person)
  static Widget person({required Color color, required double size}) {
    return SvgPicture.asset(
      'assets/icons/nav/person.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }

  /// Ícono de Notificaciones (material-symbols:notifications)
  static Widget notifications({required Color color, required double size}) {
    return SvgPicture.asset(
      'assets/icons/nav/notifications.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
