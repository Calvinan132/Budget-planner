class ApiEndpoints {
  // Base URL defaults to live Render backend; override via --dart-define=API_BASE_URL=... for local dev
  static String baseUrl = const String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://budget-planner-backend-5m61.onrender.com/api',
  );

  // Auth
  static const String syncUser = '/users/sync';
  static const String resetFinancialData = '/users/reset-financial-data';
  static const String sendEmailOtp = '/auth/otp/send';
  static const String verifyEmailOtp = '/auth/otp/verify';
  static const String signInWithUsername = '/auth/username/sign-in';
  static const String username = '/auth/username';

  // Master Budget Plan
  static const String createPlan = '/plans';
  static const String currentPlan = '/plans/current';

  // Daily Check-in
  static const String todayExpenses = '/daily/today';
  static const String checkInExpense = '/daily/check-in';
  static const String unexpectedExpense = '/daily/unexpected-expense';

  // Reports & History
  static const String monthlyReport = '/reports/monthly';
  static const String historyReport = '/reports/history';

  // Savings Goals
  static const String goals = '/goals';

  // Custom Expense Categories
  static const String categories = '/categories';
}
