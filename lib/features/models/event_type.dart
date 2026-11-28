import 'package:flutter/material.dart';

class EventType {
  final int id;
  final String code;
  final String name;
  final String color;
  final String? iconName;
  final String? description;
  final int confirmationsRequired;

  EventType({
    required this.id,
    required this.code,
    required this.name,
    required this.color,
    this.iconName,
    this.description,
    required this.confirmationsRequired,
  });

  IconData get iconData {
    switch ((iconName ?? code).toLowerCase().replaceAll(' ', '_')) {
      case 'person':
      case 'person_search':
      case 'theft':
      case 'robbery':
      case 'zadziba':
      case 'zādzība':
        return Icons.person_search;
      case 'gps_fixed':
      case 'gun':
      case 'shooting':
        return Icons.gps_fixed;
      case 'assault':
      case 'violence':
      case 'attack':
        return Icons.personal_injury;
      case 'local_fire_department':
      case 'fire':
        return Icons.local_fire_department;
      case 'car_crash':
      case 'accident':
      case 'traffic':
        return Icons.car_crash;
      case 'warning':
      case 'warning_amber':
      case 'medical':
        return Icons.medical_services;
      default:
        return Icons.warning_amber_rounded;
    }
  }

  Color get displayColor {
    final value = color.trim().replaceFirst('#', '');
    if (value.isNotEmpty) {
      final parsed = int.tryParse(value, radix: 16);
      if (parsed != null) {
        return Color(value.length <= 6 ? 0xFF000000 | parsed : parsed);
      }
    }

    switch (value.toLowerCase()) {
      case 'red':
        return Colors.redAccent;
      case 'orange':
        return Colors.deepOrange;
      case 'yellow':
        return Colors.amber;
      case 'blue':
        return Colors.blue;
      case 'green':
        return Colors.green;
      default:
        return Colors.blueGrey;
    }
  }

  factory EventType.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final id = rawId is int ? rawId : int.tryParse('$rawId');
    if (id == null) {
      throw FormatException('Event type has no valid id: $json');
    }

    final rawConfirmations = json['confirmations_required'];
    return EventType(
      id: id,
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      color: json['color']?.toString() ?? '',
      iconName: (json['icon'] ?? json['icon_name'])?.toString(),
      description: json['description']?.toString(),
      confirmationsRequired: rawConfirmations is int
          ? rawConfirmations
          : int.tryParse('$rawConfirmations') ?? 0,
    );
  }
}
