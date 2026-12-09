import '../../locator.dart';
import '../../models/branchConciseModel.dart';
import '../../models/companyConciseModel.dart';
import '../../resources/endpoints.dart';
import '../../shared/GlobalCache.dart';
import 'requestService.dart';

class ResultService {
  final RequestService _requestService = locator<RequestService>();
  final GlobalCache _cache = locator<GlobalCache>();
  final Map<String, Future<List<dynamic>?>> _studentDetailsCache = {};

  Future<List<BranchConciseModel>> searchBranches(
      List<BranchConciseModel> branches, String query) async {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return branches;
    final matches = <BranchConciseModel>[];
    final candidates = <BranchConciseModel>[];
    for (final branch in branches) {
      if (branch.studentBranchName.toLowerCase().contains(needle)) {
        matches.add(branch);
      } else {
        candidates.add(branch);
      }
    }
    final studentMatches = await _searchStudentGroups(
        candidates, (group) => group.studentDetails, needle);
    return branches
        .where((group) =>
            matches.contains(group) || studentMatches.contains(group))
        .toList();
  }

  Future<List<CompanyConciseModel>> searchCompanies(
      List<CompanyConciseModel> companies, String query) async {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return companies;
    final matches = <CompanyConciseModel>[];
    final candidates = <CompanyConciseModel>[];
    for (final company in companies) {
      if (company.companyName.toLowerCase().contains(needle)) {
        matches.add(company);
      } else {
        candidates.add(company);
      }
    }
    final studentMatches =
        await _searchStudentGroups(candidates, (group) => group.detail, needle);
    return companies
        .where((group) =>
            matches.contains(group) || studentMatches.contains(group))
        .toList();
  }

  Future<Set<T>> _searchStudentGroups<T>(
      List<T> groups, String Function(T) endpointFor, String needle) async {
    // Detail endpoints are fetched only after an explicit search submission.
    // Four concurrent requests avoids flooding the portal on a broad query.
    var next = 0;
    final matches = <T>{};
    Future<void> worker() async {
      while (next < groups.length) {
        final index = next++;
        final group = groups[index];
        final endpoint = endpointFor(group);
        try {
          var pending = _studentDetailsCache[endpoint];
          if (pending == null) {
            pending = _fetchStudentRows(endpoint);
            _studentDetailsCache[endpoint] = pending;
          }
          final rows = await pending;
          if (rows == null) _studentDetailsCache.remove(endpoint);
          if (rows != null &&
              rows.any((row) {
                final name =
                    (row['studentName'] ?? '').toString().toLowerCase();
                final enrollment = (row['studentEnrolmentNumber'] ?? '')
                    .toString()
                    .toLowerCase();
                return name.contains(needle) || enrollment.contains(needle);
              })) {
            matches.add(group);
          }
        } catch (_) {
          // A failed detail request should not hide groups matched by name.
        }
      }
    }

    await Future.wait(
        List.generate(groups.length < 4 ? groups.length : 4, (_) => worker()));
    return matches;
  }

  Future<List<dynamic>?> _fetchStudentRows(String endpoint) async {
    final data =
        await _requestService.makeGetRequest(EndPoints.RESULTS_HOST + endpoint);
    if (data is List) return data.cast<dynamic>();
    return null;
  }

  Future<List<CompanyConciseModel>?> companyWiseResults(
      int yearIndex, int internSwitch) async {
    if (_cache.companyWiseResults != null) {
      return _cache.companyWiseResults;
    }
    List<CompanyConciseModel> _companyResults = [];
    var _data = await _requestService.makeGetRequest(EndPoints.RESULTS_HOST +
        EndPoints.year(yearIndex) +
        EndPoints.RESULTS_COMPANY[internSwitch] +
        EndPoints.WITH_INDEX);
    if (_data == -2) return null;
    if (_data != -1 && _data != -2) {
      for (var r in _data) {
        _companyResults.add(CompanyConciseModel.fromJson(r));
      }
      if (_companyResults.length >= 0) {
        _cache.companyWiseResults = _companyResults;
      }
    }
    return _companyResults;
  }

  Future<List<BranchConciseModel>?> branchWiseResults(
      int yearIndex, int internSwitch) async {
    if (_cache.branchWiseResults != null) {
      return _cache.branchWiseResults;
    }
    List<BranchConciseModel> _branchResults = [];
    var _data = await _requestService.makeGetRequest(EndPoints.RESULTS_HOST +
        EndPoints.year(yearIndex) +
        EndPoints.RESULTS_BRANCH[internSwitch] +
        EndPoints.WITH_INDEX);
    if (_data == -2) return null;
    if (_data != -1 && _data != -2) {
      for (var r in _data) {
        _branchResults.add(BranchConciseModel.fromJson(r));
      }
      if (_branchResults.length >= 0) _cache.branchWiseResults = _branchResults;
    }
    return _branchResults;
  }
}
