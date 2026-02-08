// lib/widgets/service_category_card.dart
import 'package:flutter/material.dart';

class ServiceCategoryCard extends StatelessWidget {
  final Map<String, dynamic> category;
  final bool isSelected;
  final VoidCallback onTap;

  const ServiceCategoryCard({
    super.key,
    required this.category,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Handle color parsing safely
    Color color;
    try {
      final colorString = (category['color'] ?? '#0A5C36').toString();
      final hexColor = colorString.startsWith('#') ? colorString : '#$colorString';
      color = Color(int.parse(hexColor.replaceAll('#', '0xFF')));
    } catch (e) {
      color = const Color(0xFF0A5C36); // Fallback color
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _getIcon(category['icon_name']?.toString()),
              size: 32,
              color: isSelected ? color : Colors.grey.shade600,
            ),
            const SizedBox(height: 8),
            Text(
              category['name']?.toString() ?? 'Service',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: isSelected ? color : Colors.grey.shade800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIcon(String? iconName) {
    if (iconName == null) return Icons.build_rounded;

    switch (iconName) {
      case 'cleaning_services': return Icons.cleaning_services_rounded;
      case 'plumbing': return Icons.plumbing_rounded;
      case 'electrical_services': return Icons.electrical_services_rounded;
      case 'computer': return Icons.computer_rounded;
      case 'handyman': return Icons.handyman_rounded;
      case 'grass': return Icons.grass_rounded;
      default: return Icons.build_rounded;
    }
  }
}