
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../services/event_type_service.dart';
import '../models/event_type.dart';
import '../../widgets/report_category_widget.dart';

class EventTypesScreen extends StatefulWidget {
  const EventTypesScreen({super.key});

  @override
  State<EventTypesScreen> createState() =>
      _EventTypesScreenState();
}

class _EventTypesScreenState extends State<EventTypesScreen> {
  final eventTypeService = EventTypeService();

  late Future<List<EventType>> eventTypesFuture;

  EventType? selectedEventType;

  @override
  void initState() {
    super.initState();
    eventTypesFuture = eventTypeService.getEventTypes();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<List<EventType>>(
        future: eventTypesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Kļūda: ${snapshot.error}'),
            );
          }

          final eventTypes = snapshot.data ?? [];

          if (eventTypes.isEmpty) {
            return const Center(
              child: Text('Nav pieejamu pasākumu tipu'),
            );
          }

          return Column(
            children: [
              const SizedBox(height: 35),

              const Text(
                "Izvēlies notikuma veidu",
                style: TextStyle(
                  fontSize: 25,
                  color: Colors.white,
                ),
              ),

              const Text(
                "Norādi, par kādu notikumu vēlies ziņot",
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.white70,
                ),
              ),

              const SizedBox(height: 35),

              Expanded(
                child: ListView.builder(
                  itemCount: eventTypes.length,
                  itemBuilder: (context, index) {
                    final eventType = eventTypes[index];

                    return ReportCategoryWidget(
                      icon: eventType.iconData,
                      teksts: eventType.name.isEmpty
                          ? eventType.code
                          : eventType.name,
                      description: eventType.description,
                      color: eventType.displayColor,
                      horizontal: true,

                      selected:
                          selectedEventType?.id ==
                          eventType.id,

                      onTap: () {
                        setState(() => selectedEventType = eventType);
                      },
                    );
                  },
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: selectedEventType == null
                        ? null
                        : () {
                            if (context.canPop()) {
                              context.pop(selectedEventType);
                            } else {
                              context.push(
                                '/Addevent',
                                extra: selectedEventType,
                              );
                            }
                          },
                    child: const Text('Turpināt'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
