import 'package:flutter/foundation.dart';
import 'package:waket/data/repositories/backend_api_repository.dart';

class LeadsProvider with ChangeNotifier {
  LeadsProvider({BackendApiRepository? repository})
    : _repository = repository ?? BackendApiRepository();

  final BackendApiRepository _repository;
  List<Map<String, dynamic>> _leads = const [];
  bool _isLoading = false;
  String? _errorMessage;

  List<Map<String, dynamic>> get leads => _leads;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _session != null;
  ApiLoginSession? _session;
  ApiLoginSession? get session => _session;

  Future<String?> login(String email, String password) async {
    _setLoading(true);
    try {
      _session = await _repository.login(email: email, password: password);
      await loadLeads();
      return _session?.role;
    } on BackendApiException catch (e) {
      _errorMessage = e.message;
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> loadLeads() async {
    _setLoading(true);
    try {
      _leads = await _repository.getLeads();
      _errorMessage = null;
    } on BackendApiException catch (e) {
      _errorMessage = e.message;
    } finally {
      _setLoading(false);
    }
  }

  void logout() {
    _repository.clearSession();
    _session = null;
    _leads = const [];
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    if (value) _errorMessage = null;
    notifyListeners();
  }
}
