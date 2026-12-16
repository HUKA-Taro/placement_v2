import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:jiffy/jiffy.dart';
import 'package:table_calendar/table_calendar.dart';

import 'baseView.dart';
import '../shared/hexColor.dart';
import '../shared/loadingPage.dart';
import '../viewmodels/CalendarViewModel.dart';
import '../models/calendarEventModel.dart';
import '../shared/notification_history_action.dart';

class CalendarView extends StatefulWidget {
  final Map<String, dynamic>? args;
  const CalendarView({super.key, this.args});

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  DateTime _focusedDay = DateTime.now();
  CalendarFormat _format = CalendarFormat.month;
  DateTime? _selectedDay;

  int getHashCode(DateTime key) {
    return key.day * 1000000 + key.month * 10000 + key.year;
  }

  @override
  Widget build(BuildContext context) {
    final double _width = MediaQuery.of(context).size.width;
    // final double _height = MediaQuery.of(context).size.height;

    return BaseView<CalendarViewModel>(
      onModelReady: (model) {
        model.populateCalendar();
      },
      builder: (context, model, child) =>
          calendarScaffold(context, model, _width),
    );
  }

  Widget calendarScaffold(
      BuildContext context, CalendarViewModel model, double _width) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        title: Text("Calendar"),
        actions: const [NotificationHistoryAction()],
        centerTitle: true,
      ),
      body: _calendarBody(context, model, _width),
    );
  }

  Widget _calendarBody(
      BuildContext context, CalendarViewModel model, double _width) {
    final colors = Theme.of(context).colorScheme;
    final LinkedHashMap events =
        LinkedHashMap<DateTime, List<CalendarEventModel>>(
            equals: isSameDay, hashCode: getHashCode)
          ..addAll(model.eventMap);
    return SingleChildScrollView(
      child: Column(
        children: <Widget>[
          TableCalendar(
            focusedDay: _focusedDay,
            firstDay: DateTime.now().subtract(
              const Duration(days: 300),
            ),
            lastDay: DateTime.now().add(
              const Duration(days: 300),
            ),
            calendarStyle: CalendarStyle(
              todayDecoration: BoxDecoration(
                color: colors.secondary,
              ),
              selectedDecoration: BoxDecoration(
                color: colors.primary,
              ),
              todayTextStyle: TextStyle(color: colors.onSecondary),
              selectedTextStyle: TextStyle(color: colors.onPrimary),
            ),
            headerStyle: HeaderStyle(
              formatButtonShowsNext: false,
            ),
            eventLoader: (day) {
              return events[day] ?? [];
            },
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            onDaySelected: (selectedDay, focusedDay) {
              if (!isSameDay(_selectedDay, selectedDay)) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                  model.onSelect(events[_selectedDay]);
                });
              }
            },
            onPageChanged: (focusedDay) {
              _focusedDay = focusedDay;
            },
            onFormatChanged: (format) {
              setState(() => _format = format);
            },
            calendarFormat: _format,
          ),
          const SizedBox(
            height: 20,
          ),
          _eventsDisplay(context, model, _width),
        ],
      ),
    );
  }

  Widget _eventsDisplay(
      BuildContext context, CalendarViewModel model, double _width) {
    if (model.isBusy) return LoadingPage();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        (model.displayUpcoming)
            ? SizedBox(
                width: _width,
                child: Container(
                  margin: EdgeInsets.fromLTRB(20, 0, 0, 10),
                  child: Text(
                    'Upcoming Events',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                        fontSize: 20),
                  ),
                ),
              )
            : const SizedBox.shrink(),
        _eventList(context, model),
      ],
    );
  }

  Widget _eventList(BuildContext context, CalendarViewModel model) {
    return ListView.builder(
      shrinkWrap: true,
      physics: ScrollPhysics(),
      itemCount: model.displayEvents.length,
      itemBuilder: (context, index) {
        CalendarEventModel item = model.displayEvents[index];
        DateTime dateObject = DateTime.parse(item.dateTime);
        var date = Jiffy.parseFromDateTime(dateObject).toLocal();
        String? col = model.displayEvents[index].color;
        return Card(
          margin: EdgeInsets.only(bottom: 1),
          elevation: 0.3,
          child: ListTile(
            title: Row(
              children: <Widget>[
                Container(
                  height: 10,
                  width: 10,
                  decoration: BoxDecoration(
                    color: (col == null || col == "")
                        ? Theme.of(context).colorScheme.primary
                        : HexColor(col),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(
                  width: 10,
                ),
                Expanded(
                  child: Text(
                    item.title + ",  " + item.description,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            subtitle: Container(
              margin: EdgeInsets.fromLTRB(20, 3, 0, 0),
              child: Text(date.Hm.toString() + ", " + date.MMMMd),
            ),
          ),
        );
      },
    );
  }
}
