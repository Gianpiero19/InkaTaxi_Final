import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class RoleSelectionModal extends StatelessWidget {
  final String? currentRole;
  final Function(String) onRoleSelected;

  const RoleSelectionModal({
    super.key,
    required this.currentRole,
    required this.onRoleSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF121212),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Selecciona tu rol',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 24),
          RoleTile(
            icon: Icons.person_rounded,
            title: 'Pasajero',
            selected: currentRole == 'passenger',
            onTap: () => onRoleSelected('passenger'),
          ),
          const SizedBox(height: 16),
          RoleTile(
            icon: Icons.directions_car_rounded,
            title: 'Conductor',
            selected: currentRole == 'driver',
            onTap: () => onRoleSelected('driver'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class RoleTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const RoleTile({
    super.key,
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: selected ? const Color(0xFFD4AF37) : Colors.white),
      title: Text(
        title,
        style: TextStyle(
          color: selected ? const Color(0xFFD4AF37) : Colors.white,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      trailing: selected ? const Icon(Icons.check, color: Color(0xFFD4AF37)) : null,
      tileColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}
