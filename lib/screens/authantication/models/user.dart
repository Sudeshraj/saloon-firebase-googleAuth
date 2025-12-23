class CustomerAuth {
  final List<String> roles;
  final String firstName;
  final String lastName;
  final String email;
  final String password;

  CustomerAuth({
    required this.roles,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.password,
  });

  Map<String, dynamic> toMap() {
    return {
      'roles': roles,
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
    };
  }
}

class CompanyAuth {
  final List<String> roles;
  final String companyName;
  final String email;
  final String password;

  CompanyAuth({
    required this.roles,
    required this.companyName,
    required this.email,
    required this.password,
  });

  Map<String, dynamic> toMap() {
    return {
      'roles': roles,
      'companyName': companyName,
      'email': email,
    };
  }
}

class UserAuth {
  final List<String> roles;
  final String name;
  final String email;
  final String provider;
  final String password;

  UserAuth({
    required this.roles,
    required this.name,
    required this.email,
    required this.provider,
    required this.password,
  });

  Map<String, dynamic> toMap() {
    return {
      'roles': roles,
      'name': name,
      'email': email,
      'provider': provider,
    };
  }
}

