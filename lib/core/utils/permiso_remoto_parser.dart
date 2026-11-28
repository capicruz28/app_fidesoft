/// Parsea el campo `permiso_remoto` de la API con tolerancia a formatos mixtos.
bool parsePermisoRemoto(dynamic value) {
  if (value == null) return false;
  if (value is bool) return value;
  if (value is int) return value != 0;
  if (value is String) {
    final normalized = value.trim().toUpperCase();
    return normalized == 'S' ||
        normalized == 'SI' ||
        normalized == 'TRUE' ||
        normalized == '1' ||
        normalized == 'Y' ||
        normalized == 'YES';
  }
  return false;
}

bool parsePermisoRemotoFromJson(Map<String, dynamic> json) {
  return parsePermisoRemoto(json['permiso_remoto']) ||
      parsePermisoRemoto(json['permisoRemoto']);
}
