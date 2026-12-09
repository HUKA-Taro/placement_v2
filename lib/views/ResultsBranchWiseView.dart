import 'package:flutter/material.dart';

import '../locator.dart';
import '../models/branchConciseModel.dart';
import '../services/generic/resultService.dart';
import '../shared/ErrorWidget.dart';
import '../shared/loadingPage.dart';
import '../viewmodels/ResultsBranchWiseViewModel.dart';
import 'baseView.dart';

class ResultsBranchWiseView extends StatefulWidget {
  final int yearSelector, internSwitch, sortSwitch;

  const ResultsBranchWiseView({
    super.key,
    required this.yearSelector,
    required this.internSwitch,
    required this.sortSwitch,
  });

  @override
  State<ResultsBranchWiseView> createState() => _ResultsBranchWiseViewState();
}

class _ResultsBranchWiseViewState extends State<ResultsBranchWiseView> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  List<BranchConciseModel>? _searchResults;
  bool _searchLoading = false;
  int _searchRequestId = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BaseView<ResultsBranchWiseViewModel>(
      onModelReady: (model) {
        model.setResultFilter(
            widget.yearSelector, widget.internSwitch, widget.sortSwitch);
      },
      builder: (context, model, child) => _resultDisplay(context, model),
    );
  }

  Widget _resultDisplay(
      BuildContext context, ResultsBranchWiseViewModel model) {
    bool filtersHaveChanged = (model.yearIndex != widget.yearSelector) ||
        (model.internSwitch != widget.internSwitch) ||
        (model.sortSwitch != widget.sortSwitch);

    if (filtersHaveChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        model.setResultFilter(
            widget.yearSelector, widget.internSwitch, widget.sortSwitch);
      });
    }
    if (model.isBusy) {
      return Center(
        child: LoadingPage(),
      );
    }
    final branchResults = model.branchResults;
    if (branchResults == null) {
      return ErrorWidgetWithRefreshCallback(onRefresh: model.refreshResults);
    }

    final filtered = _query.isEmpty
        ? branchResults
        : (_searchResults ?? <BranchConciseModel>[]);

    return Column(
      children: [
        _searchBar(model),
        if (_searchLoading) const LinearProgressIndicator(minHeight: 2),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
                'Total offers: ${branchResults.fold<int>(0, (sum, row) => sum + (int.tryParse(row.selected) ?? 0))} · Showing ${filtered.length} of ${branchResults.length}')),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(branchResults.isEmpty
                      ? "No Results Found"
                      : "No matching branches"),
                )
              : RefreshIndicator(
                  onRefresh: model.refreshResults,
                  child: ListView.builder(
                    itemCount: filtered.length,
                    padding: EdgeInsets.zero,
                    itemBuilder: (context, index) {
                      final result = filtered[index];
                      return Card(
                        elevation: 0.3,
                        margin: const EdgeInsets.only(bottom: 1),
                        child: ListTile(
                          title: Text(
                            result.studentBranchName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              height: 1.1,
                              fontSize: 15,
                            ),
                          ),
                          subtitle: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "Degree: ${result.studentDegree}",
                                style: const TextStyle(height: 1.85),
                              ),
                              Text(
                                "Selected: ${result.selected}",
                                style: const TextStyle(height: 1.85),
                              ),
                            ],
                          ),
                          onTap: () {
                            Navigator.of(context).pushNamed(
                              '/result_details_branchwise',
                              arguments: {
                                'url': result.studentDetails,
                                'sort': widget.sortSwitch,
                              },
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _searchBar(ResultsBranchWiseViewModel model) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
            if (_searchController.text.isNotEmpty)
              IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchRequestId++;
                    _searchController.clear();
                    setState(() {
                      _query = '';
                      _searchResults = null;
                      _searchLoading = false;
                    });
                  }),
            IconButton(
                icon: const Icon(Icons.search),
                tooltip: 'Search',
                onPressed: () => _submitSearch(model)),
          ]),
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _submitSearch(model),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  Future<void> _submitSearch(ResultsBranchWiseViewModel model) async {
    final requestId = ++_searchRequestId;
    final value = _searchController.text.trim();
    if (value.isEmpty) {
      setState(() {
        _query = '';
        _searchResults = null;
        _searchLoading = false;
      });
      return;
    }
    setState(() => _searchLoading = true);
    try {
      final results = await locator<ResultService>()
          .searchBranches(model.branchResults ?? const [], value);
      if (mounted && requestId == _searchRequestId)
        setState(() {
          _query = value;
          _searchResults = results;
        });
    } finally {
      if (mounted && requestId == _searchRequestId) {
        setState(() => _searchLoading = false);
      }
    }
  }
}
