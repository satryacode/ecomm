import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/viewmodels/auth_view_model.dart';

const _jsonHeaders = {'content-type': 'application/json'};

const _loginOk =
    '{"token":"1|abcdef","user":{"id":1,"name":"Kasir Kantin","username":"kasir"}}';

const _loginRejected =
    '{"message":"Username atau password salah.",'
    '"errors":{"username":["Username atau password salah."]}}';

void main() {
  test('a successful login stores the cashier name and flips isLoggedIn',
      () async {
    final auth = AuthViewModel(ApiService(client: MockClient((request) async {
      return http.Response(_loginOk, 200, headers: _jsonHeaders);
    })));

    expect(auth.isLoggedIn, false);

    await auth.login('kasir', 'kasir123');

    expect(auth.isLoggedIn, true);
    expect(auth.cashierName, 'Kasir Kantin');
    expect(auth.errorMessage, isNull);
    expect(auth.isLoading, false);
  });

  test('wrong credentials leave the app logged out with a readable message',
      () async {
    final auth = AuthViewModel(ApiService(client: MockClient((request) async {
      return http.Response(_loginRejected, 422, headers: _jsonHeaders);
    })));

    await auth.login('kasir', 'salah');

    expect(auth.isLoggedIn, false);
    expect(auth.errorMessage, 'Username atau password salah.');
    expect(auth.isLoading, false);
  });

  test('a second login attempt clears the previous error', () async {
    var attempts = 0;
    final auth = AuthViewModel(ApiService(client: MockClient((request) async {
      attempts++;
      if (attempts == 1) {
        return http.Response(_loginRejected, 422, headers: _jsonHeaders);
      }
      return http.Response(_loginOk, 200, headers: _jsonHeaders);
    })));

    await auth.login('kasir', 'salah');
    expect(auth.errorMessage, isNotNull);

    await auth.login('kasir', 'kasir123');

    expect(auth.errorMessage, isNull);
    expect(auth.isLoggedIn, true);
  });

  test('logout forgets the cashier even if the request fails', () async {
    var failLogout = false;
    final auth = AuthViewModel(ApiService(client: MockClient((request) async {
      if (failLogout) throw http.ClientException('connection lost');
      return http.Response(_loginOk, 200, headers: _jsonHeaders);
    })));
    await auth.login('kasir', 'kasir123');
    expect(auth.isLoggedIn, true);

    failLogout = true;
    await auth.logout();

    expect(auth.isLoggedIn, false);
    expect(auth.isLoading, false);
  });
}
