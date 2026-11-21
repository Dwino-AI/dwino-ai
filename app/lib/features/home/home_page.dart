import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

/// Session list of the Active_Workspace. The list, New Session and the credit request entry come with tasks 12 and 17.
class HomePage extends StatelessWidget {
  final String workspaceId;
  const HomePage({super.key, required this.workspaceId});

  @override
  Widget build(BuildContext context) =>
      Center(child: EmptyState(icon: Icons.draw_outlined, message: context.tr.home.emptyMessage));
}
