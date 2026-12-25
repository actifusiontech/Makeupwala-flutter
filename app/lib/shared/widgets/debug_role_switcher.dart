import 'package:flutter/material.dart';

class DebugRoleSwitcher extends StatelessWidget {
  const DebugRoleSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 100,
      right: 0,
      child: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: 250,
          child: ExpansionTile(
            title: const Icon(Icons.bug_report, color: Colors.red),
            backgroundColor: Colors.white,
            collapsedBackgroundColor: Colors.white.withOpacity(0.5),
            children: [
              _roleButton(context, 'customer', 'Customer'),
              _roleButton(context, 'artist', 'Artist'),
              _roleButton(context, 'brand', 'Brand'),
              _roleButton(context, 'academy', 'Academy'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roleButton(BuildContext context, String role, String label) {
    return ListTile(
      title: Text(role.toUpperCase()),
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Switching to $label role (UI only)')),
        );
      },
    );
  }
}
