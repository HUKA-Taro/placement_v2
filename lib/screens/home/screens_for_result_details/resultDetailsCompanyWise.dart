import 'dart:async';

import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';

import '../../../models/companyWiseStudentModel.dart';
import '../../../resources/endpoints.dart';
import '../../../services/api_models/fetchService.dart';
import '../../../services/cgpa_lookup_service.dart';
import '../../../shared/ErrorWidget.dart';
import '../../../shared/loadingPage.dart';

class ResultDetailsCompanyWise extends StatefulWidget {
  final dynamic args;
  ResultDetailsCompanyWise({super.key, required this.args});

  @override
  _ResultDetailsCompanyWiseState createState() =>
      _ResultDetailsCompanyWiseState();
}

class _ResultDetailsCompanyWiseState extends State<ResultDetailsCompanyWise> {
  final _fetch = FetchService();
  final TextEditingController _searchController = TextEditingController();
  List<CompantWiseStudentModel> _results = [];
  late Future<void> _resultsFuture;
  bool _isSearching = false;
  String _query = '';
  bool _profileLinks = false;
  bool _showCgpa = false;
  bool _cgpaLoading = false;
  final _cgpaLookup = CgpaLookupService();
  final Map<String, CgpaHistory?> _cgpaHistory = {};
  final Set<String> _cgpaLoaded = {};

  @override
  void initState() {
    super.initState();
    _resultsFuture = _fetchResults();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSearching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isSearching) {
          _closeSearch();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _isSearching
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: 'Close search',
                  onPressed: _closeSearch,
                )
              : null,
          title: _isSearching
              ? TextField(
                  autofocus: true,
                  maxLines: 1,
                  cursorColor: Colors.white,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    hintText: 'Search',
                    border: InputBorder.none,
                    hintStyle: TextStyle(color: Colors.white70),
                  ),
                  controller: _searchController,
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                )
              : const Text('Company Results'),
          actions: [
            IconButton(
              isSelected: _showCgpa,
              tooltip: _showCgpa ? 'Hide CGPA' : 'Show CGPA',
              icon: const Icon(Icons.school_outlined),
              selectedIcon: const Icon(Icons.school),
              onPressed: _toggleCgpa,
            ),
            IconButton(
              isSelected: _profileLinks,
              tooltip: _profileLinks
                  ? 'Disable profile links'
                  : 'Enable profile links',
              icon: const Icon(Icons.link_off),
              selectedIcon: const Icon(Icons.link),
              onPressed: () => setState(() => _profileLinks = !_profileLinks),
            ),
            if (!_isSearching)
              IconButton(
                onPressed: () => setState(() => _isSearching = true),
                icon: const Icon(Icons.search_rounded),
                tooltip: 'Search results',
              ),
          ],
        ),
        body: _companyResults(context),
      ),
    );
  }

  void _closeSearch() {
    setState(() {
      _isSearching = false;
      _query = '';
      _searchController.clear();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleCgpa() async {
    if (_showCgpa) {
      setState(() => _showCgpa = false);
      return;
    }
    setState(() => _showCgpa = true);
    await _loadCgpa();
  }

  Future<void> _loadCgpa() async {
    if (_cgpaLoading) return;
    final ids = _results
        .map((row) => row.studentEnrolmentNumber?.trim() ?? '')
        .where((id) =>
            RegExp(r'^\d{8}$').hasMatch(id) && !_cgpaLoaded.contains(id))
        .toSet()
        .toList();
    if (ids.isEmpty) return;
    if (mounted) setState(() => _cgpaLoading = true);
    for (var offset = 0; offset < ids.length; offset += 4) {
      final batch = ids.skip(offset).take(4).toList();
      final values = await Future.wait(batch.map((id) async {
        try {
          return await _cgpaLookup.lookup(id);
        } catch (_) {
          return null;
        }
      }));
      if (!mounted) return;
      setState(() {
        for (var index = 0; index < batch.length; index++) {
          _cgpaHistory[batch[index]] = values[index];
          _cgpaLoaded.add(batch[index]);
        }
      });
      if (offset + 4 < ids.length) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
    if (mounted) setState(() => _cgpaLoading = false);
  }

  Widget _cgpaLine(String enrollment) {
    if (!_showCgpa || !RegExp(r'^\d{8}$').hasMatch(enrollment)) {
      return const SizedBox.shrink();
    }
    final history = _cgpaHistory[enrollment];
    final latest = history?.latest;
    final value = latest?.cgpa?.toStringAsFixed(2) ??
        (_cgpaLoaded.contains(enrollment) ? 'Unavailable' : 'Loading…');
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          Text('CGPA (Sem ${latest?.semester ?? '—'}): $value'),
          TextButton(
            onPressed: () => _showCgpaHistory(enrollment, history),
            style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8)),
            child: const Text('History'),
          ),
        ],
      ),
    );
  }

  void _showCgpaHistory(String enrollment, CgpaHistory? history) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('CGPA history · $enrollment'),
        content: SizedBox(
          width: double.maxFinite,
          child: history == null || history.entries.isEmpty
              ? const Center(child: Text('CGPA/SGPA history unavailable'))
              : ListView(
                  shrinkWrap: true,
                  children: history.entries.reversed
                      .map((entry) => ListTile(
                            dense: true,
                            title: Text('Semester ${entry.semester}'),
                            subtitle: Text(
                              'CGPA: ${entry.cgpa?.toStringAsFixed(2) ?? 'Unavailable'}  |  '
                              'SGPA: ${entry.sgpa?.toStringAsFixed(2) ?? 'Unavailable'}',
                            ),
                          ))
                      .toList(),
                ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'))
        ],
      ),
    );
  }

  Widget _companyResults(BuildContext context) {
    return FutureBuilder(
      future: _resultsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return LoadingPage();
        }
        if (snapshot.hasError) {
          return ErrorWidgetWithRefreshCallback(onRefresh: _refreshResults);
        }
        final results = _query.isEmpty
            ? _results
            : _results.where((result) {
                final accepted = result.hasAccepted.trim().toLowerCase();
                if (_query == 'yes' || _query == 'no')
                  return accepted == _query;
                return result.studentName.toLowerCase().contains(_query) ||
                    result.studentBranchName.toLowerCase().contains(_query) ||
                    (result.studentEnrolmentNumber
                            ?.toLowerCase()
                            .contains(_query) ??
                        false);
              }).toList();
        if (results.isEmpty) {
          return Center(
            child: Text(
              _query.isEmpty ? 'No results available' : 'No matching results',
            ),
          );
        }

        return ListView.builder(
          itemCount: results.length,
          padding: EdgeInsets.all(0),
          shrinkWrap: true,
          itemBuilder: (context, index) {
            final id = results[index].studentEnrolmentNumber?.trim() ?? '';
            final canOpen =
                _profileLinks && id != '0' && RegExp(r'^\d+$').hasMatch(id);
            return Card(
              margin: EdgeInsets.only(bottom: 1),
              elevation: 0.2,
              child: ListTile(
                onTap: canOpen
                    ? () async {
                        final uri =
                            Uri.https('channeli.in', '/student_profile/$id/');
                        var launched = false;
                        try {
                          launched = await launchUrl(uri,
                              mode: LaunchMode.externalApplication);
                        } catch (_) {}
                        if (!launched && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Could not open the Channel i profile.')),
                          );
                        }
                      }
                    : null,
                title: Text(
                  results[index].studentName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color:
                        canOpen ? Theme.of(context).colorScheme.primary : null,
                    decoration: canOpen ? TextDecoration.underline : null,
                  ),
                ),
                subtitle: Container(
                  padding: EdgeInsets.only(bottom: 5),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        results[index].studentBranchName,
                        style: TextStyle(height: 1.6),
                      ),
                      Text(
                        "Accepted: " + results[index].hasAccepted,
                        style: TextStyle(height: 1.6),
                      ),
                      _cgpaLine(id),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _refreshResults() async {
    setState(() {
      _resultsFuture = _fetchResults();
    });
    await _resultsFuture;
  }

  Future<void> _fetchResults() async {
    List<CompantWiseStudentModel> _studentResults = [];
    var _data = await _fetch
        .fetchDataService(EndPoints.RESULTS_HOST + widget.args['url']);
    if (_data == null || _data == -1) {
      throw Exception('Failed to fetch company results');
    }
    for (var r in _data) {
      _studentResults.add(CompantWiseStudentModel.fromJson(r));
    }
    if (widget.args['sort'] == 1 || widget.args['sort'] == 2) {
      _studentResults.sort((a, b) =>
          (widget.args['sort'] == 2 ? -1 : 1) *
          a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase()));
    }
    if (widget.args['sort'] == 3)
      _studentResults = _studentResults.reversed.toList();
    if (!mounted) return;
    setState(() => _results = _studentResults);
    if (_showCgpa) unawaited(_loadCgpa());
  }
}
