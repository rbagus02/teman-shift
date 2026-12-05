import 'package:flutter/material.dart';

/// Bottom sheet untuk memilih identitas pengguna aktif dengan filter pencarian nama.
class UserPickerSheet extends StatefulWidget {
  const UserPickerSheet({
    super.key,
    required this.names,
    required this.title,
    this.selectedName,
    this.allowDismiss = true,
  });

  final List<String> names;
  final String title;
  final String? selectedName;
  final bool allowDismiss;

  static Future<String?> show(
    BuildContext context, {
    required List<String> names,
    String title = 'Pilih Pengguna Aktif',
    String? selectedName,
    bool allowDismiss = true,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      isDismissible: allowDismiss,
      enableDrag: allowDismiss,
      useSafeArea: true,
      builder: (context) => UserPickerSheet(
        names: names,
        title: title,
        selectedName: selectedName,
        allowDismiss: allowDismiss,
      ),
    );
  }

  @override
  State<UserPickerSheet> createState() => _UserPickerSheetState();
}

class _UserPickerSheetState extends State<UserPickerSheet> {
  final TextEditingController _filterController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final normalizedQuery = _query.trim().toLowerCase();
    final filteredNames = normalizedQuery.isEmpty
        ? widget.names
        : widget.names
            .where((name) => name.toLowerCase().contains(normalizedQuery))
            .toList(growable: false);

    return PopScope(
      canPop: widget.allowDismiss,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (widget.allowDismiss)
                        IconButton(
                          tooltip: 'Tutup',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: TextField(
                    controller: _filterController,
                    onChanged: (value) => setState(() => _query = value),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Filter nama Anda...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              tooltip: 'Hapus filter',
                              onPressed: () {
                                _filterController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.clear),
                            )
                          : null,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: filteredNames.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Nama tidak ditemukan.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: filteredNames.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final name = filteredNames[index];
                            final isSelected = name == widget.selectedName;
                            return ListTile(
                              title: Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: isSelected
                                  ? Icon(
                                      Icons.check_circle,
                                      color: theme.colorScheme.primary,
                                    )
                                  : null,
                              selected: isSelected,
                              onTap: () => Navigator.of(context).pop(name),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
