import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/event_type_service.dart';
import '../../services/report_service.dart';
import '../../widgets/app_navigation_bar.dart';
import '../../widgets/report_category_widget.dart';
import '../models/event_type.dart';

class AddEvent extends StatefulWidget {
  const AddEvent({super.key, this.initialEventType});

  final EventType? initialEventType;

  @override
  State<AddEvent> createState() => _AddEventState();
}

class _AddEventState extends State<AddEvent> {
  final _eventTypeService = EventTypeService();
  final _reportService = ReportService();
  late final Future<List<EventType>> _eventTypesFuture;

  EventType? selectedEventType;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    selectedEventType = widget.initialEventType;
    _eventTypesFuture = _eventTypeService.getEventTypes();
  }

  Future<void> _chooseEventType() async {
    final result = await context.push<Object?>('/events');
    if (!mounted || result is! EventType) return;
    setState(() => selectedEventType = result);
  }

  Future<void> _sendReport() async {
    final eventType = selectedEventType;
    if (eventType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vispirms izvēlies notikuma veidu.')),
      );
      return;
    }
    if (_sending) return;

    if (Supabase.instance.client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lai nosūtītu brīdinājumu, vispirms pieslēdzies.'),
        ),
      );
      context.go('/login');
      return;
    }

    setState(() => _sending = true);
    try {
      await _reportService.addReport(
        title: eventType.name.isEmpty ? eventType.code : eventType.name,
        description: eventType.description ?? '',
        category: eventType.code,
        location: 'Nav norādīta',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Brīdinājums nosūtīts!')),
      );
      context.go('/');
    } on PostgrestException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Neizdevās nosūtīt brīdinājumu: ${error.message}')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Neizdevās nosūtīt brīdinājumu: $error')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _buildEventTypeChoices(double availableWidth) {
    final tileWidth = (availableWidth - 32) / 2;

    return FutureBuilder<List<EventType>>(
      future: _eventTypesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return Text(
            'Neizdevās ielādēt notikumu veidus: ${snapshot.error}',
            style: const TextStyle(color: Colors.redAccent),
          );
        }

        final types = snapshot.data ?? const <EventType>[];
        if (types.isEmpty) {
          return const Text(
            'Nav pieejamu notikumu veidu.',
            style: TextStyle(color: Colors.white70),
          );
        }

        final suggestions = types.take(3).toList();
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            ...suggestions.map(
              (eventType) => ReportCategoryWidget(
                width: tileWidth,
                height: 88,
                icon: eventType.iconData,
                teksts: eventType.name.isEmpty ? eventType.code : eventType.name,
                color: eventType.displayColor,
                selected: selectedEventType?.id == eventType.id,
                onTap: () => setState(() => selectedEventType = eventType),
              ),
            ),
            ReportCategoryWidget(
              width: tileWidth,
              height: 88,
              icon: Icons.more_horiz,
              teksts: 'Citi',
              color: Colors.blueGrey,
              onTap: _chooseEventType,
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final eventType = selectedEventType;
    final selectedName = eventType == null
        ? ''
        : (eventType.name.isEmpty ? eventType.code : eventType.name);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/');
                            }
                          },
                          icon: const Icon(Icons.arrow_back),
                        ),
                        Text(
                          eventType == null ? 'Jauns brīdinājums' : 'Ziņo par notikumu',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (eventType == null) ...[
                      const Text(
                        'Izvēlies notikuma veidu',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      LayoutBuilder(
                        builder: (context, constraints) =>
                            _buildEventTypeChoices(constraints.maxWidth),
                      ),
                    ] else ...[
                      const Text(
                        'Norādi notikuma veidu un pievieno detaļas',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                      const SizedBox(height: 24),
                      ReportCategoryWidget(
                        icon: eventType.iconData,
                        teksts: selectedName,
                        description: eventType.description,
                        color: eventType.displayColor,
                        selected: true,
                        horizontal: true,
                        trailing: SizedBox(
                          width: 120,
                          child: OutlinedButton.icon(
                            onPressed: _chooseEventType,
                            icon: const Icon(
                              Icons.swap_horiz,
                              color: Colors.redAccent,
                            ),
                            label: const Text(
                              'Mainīt\nnotikumu',
                              textAlign: TextAlign.center,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(
                                color: Colors.redAccent,
                                width: 2,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: _sending ? null : _sendReport,
                  icon: _sending
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded),
                  label: Text(
                    _sending ? 'Nosūta...' : 'Nosūtīt brīdinājumu',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.blueGrey,
                    textStyle: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppNavigationBar(selectedIndex: 2),
    );
  }
}
