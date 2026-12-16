import 'package:flutter/material.dart';

import '../resources/strings.dart';
import '../screens/home/screen_for_results/bottomSheetForm.dart';
import '../viewmodels/ResultPageViewModel.dart';
import 'ResultsBranchWiseView.dart';
import 'ResultsCompanyWiseView.dart';
import 'baseView.dart';
import '../shared/notification_history_action.dart';

class ResultPageView extends StatefulWidget {
  ResultPageView({super.key});

  @override
  _ResultPageViewState createState() => _ResultPageViewState();
}

class _ResultPageViewState extends State<ResultPageView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    _tabController = TabController(vsync: this, length: 2);
    super.initState();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<Tab> _profileTabs = <Tab>[
    Tab(
      text: Strings.RESULT_TABBAR[0],
    ),
    Tab(
      text: Strings.RESULT_TABBAR[1],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final double _width = MediaQuery.of(context).size.width;

    return BaseView<ResultPageViewModel>(
      onModelReady: (model) {
        model.retrieveCache();
      },
      builder: (context, model, child) => _resultStack(context, model, _width),
    );
  }

  Widget _resultStack(
      BuildContext context, ResultPageViewModel model, double _width) {
    return Stack(
      children: <Widget>[
        _resultsView(context, model),
        Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: EdgeInsets.fromLTRB(0, 0, 10, 10),
            child: FloatingActionButton(
              backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
              onPressed: () {
                showModalBottomSheet<Map<String, int>>(
                    context: context,
                    isScrollControlled: true,
                    builder: (context) {
                      return SafeArea(
                        child: BottomSheetForm(
                          yearSelectionVariable: model.yearSelectionVariable,
                          resultTypeVariable: model.resultTypeVariable,
                          sortVariable: model.sortVariable,
                        ),
                      );
                    }).then((value) {
                  if (value != null) {
                    model.setFields(
                        value['year'], value['type'], value['sort']);
                  }
                });
              },
              child: const Icon(
                Icons.filter_list,
              ),
            ),
          ),
        )
      ],
    );
  }

  Widget _resultsView(BuildContext context, ResultPageViewModel model) {
    return Column(children: [
      Material(
          color: Theme.of(context).appBarTheme.backgroundColor,
          child: Column(children: [
            Row(children: [
              const Expanded(
                  child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Results',
                          style:
                              TextStyle(color: Colors.white, fontSize: 20)))),
              const NotificationHistoryAction(),
            ]),
            _resultsListPage(context, model),
          ])),
      Expanded(
          child: TabBarView(controller: _tabController, children: [
        ResultsBranchWiseView(
            yearSelector: model.yearSelectionVariable,
            internSwitch: model.resultTypeVariable,
            sortSwitch: model.sortVariable),
        ResultsCompanyWiseView(
            yearSelector: model.yearSelectionVariable,
            internSwitch: model.resultTypeVariable,
            sortSwitch: model.sortVariable),
      ])),
    ]);
  }

  PreferredSizeWidget _resultsListPage(
      BuildContext context, ResultPageViewModel model) {
    return TabBar(
      controller: _tabController,
      tabs: _profileTabs,
      unselectedLabelColor: Colors.white70,
      labelColor: Colors.white,
      indicatorPadding: EdgeInsets.only(top: 10),
      indicatorColor: Colors.white,
      indicatorWeight: 6.0,
      onTap: (index) {},
    );
  }
}
