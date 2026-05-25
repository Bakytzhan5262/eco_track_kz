import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('eco_track_kz.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return openDatabase(
      path,
      version: 11,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        email TEXT NOT NULL,
        role TEXT NOT NULL,
        points INTEGER NOT NULL DEFAULT 0,
        rank TEXT NOT NULL DEFAULT '',
        password_hash TEXT NOT NULL DEFAULT '',
        password_salt TEXT NOT NULL DEFAULT '',
        auth_provider TEXT NOT NULL DEFAULT 'email',
        is_active INTEGER NOT NULL DEFAULT 1,
        email_verified INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        last_login_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE point_requests (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        type TEXT NOT NULL,
        description TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        photo_path TEXT,
        before_photo_path TEXT,
        after_photo_path TEXT,
        preferred_solution TEXT NOT NULL DEFAULT 'self',
        severity TEXT NOT NULL DEFAULT 'small',
        submitted_for_review_at TEXT,
        reviewed_at TEXT,
        event_id TEXT,
        resolved_by_user_id TEXT,
        status TEXT NOT NULL,
        admin_comment TEXT,
        created_at TEXT NOT NULL,
        is_urgent INTEGER NOT NULL DEFAULT 0,
        task_scope TEXT NOT NULL DEFAULT 'individual',
        participation_mode TEXT NOT NULL DEFAULT 'solo',
        hazard_level TEXT NOT NULL DEFAULT 'low',
        requires_official_response INTEGER NOT NULL DEFAULT 0,
        priority TEXT NOT NULL DEFAULT 'low',
        assigned_department TEXT NOT NULL DEFAULT 'none',
        service_status TEXT NOT NULL DEFAULT 'none'
      )
    ''');

    await db.execute('''
      CREATE TABLE points (
        id TEXT PRIMARY KEY,
        request_id TEXT NOT NULL,
        type TEXT NOT NULL,
        description TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        status TEXT NOT NULL,
        created_at TEXT NOT NULL,
        is_urgent INTEGER NOT NULL DEFAULT 0,
        task_scope TEXT NOT NULL DEFAULT 'individual',
        participation_mode TEXT NOT NULL DEFAULT 'solo',
        hazard_level TEXT NOT NULL DEFAULT 'low',
        requires_official_response INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE events (
        id TEXT PRIMARY KEY,
        point_id TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        event_type TEXT NOT NULL,
        created_by TEXT NOT NULL,
        event_date TEXT NOT NULL,
        status TEXT NOT NULL,
        access_type TEXT NOT NULL DEFAULT 'public',
        organization_required INTEGER NOT NULL DEFAULT 0,
        max_participants INTEGER NOT NULL DEFAULT 10,
        reward_points INTEGER NOT NULL DEFAULT 25,
        leader_reward_points INTEGER NOT NULL DEFAULT 40,
        leader_user_id TEXT,
        duration_minutes INTEGER NOT NULL DEFAULT 120,
        before_photo_path TEXT,
        after_photo_path TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE participants (
        id TEXT PRIMARY KEY,
        event_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        joined_at TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'participant',
        status TEXT NOT NULL DEFAULT 'joined',
        earned_points INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE messages (
        id TEXT PRIMARY KEY,
        event_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        text TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE rewards (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        cost INTEGER NOT NULL,
        stock INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE redemptions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        reward_id TEXT NOT NULL,
        code TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE report_submissions (
        id TEXT PRIMARY KEY,
        event_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        before_photo_path TEXT,
        after_photo_path TEXT,
        comment TEXT NOT NULL,
        status TEXT NOT NULL,
        admin_comment TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE individual_task_assignments (
        id TEXT PRIMARY KEY,
        point_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        status TEXT NOT NULL,
        assigned_at TEXT NOT NULL,
        completed_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE individual_task_reports (
        id TEXT PRIMARY KEY,
        assignment_id TEXT NOT NULL,
        point_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        photo_path TEXT,
        comment TEXT NOT NULL,
        status TEXT NOT NULL,
        admin_comment TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE user_notifications (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        type TEXT NOT NULL,
        related_id TEXT,
        is_read INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE user_points_history (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        points_delta INTEGER NOT NULL,
        reason TEXT NOT NULL,
        related_id TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await _createIndexes(db);
  }

  Future<void> _createIndexes(Database db) async {
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_users_email ON users(email)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_point_requests_user_id ON point_requests(user_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_points_request_id ON points(request_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_events_point_id ON events(point_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_participants_event_id ON participants(event_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_participants_user_id ON participants(user_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notifications_user_id ON user_notifications(user_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_points_history_user_id ON user_points_history(user_id)',
    );
  }

  Future<void> _safeAddColumn(
      Database db,
      String table,
      String column,
      String definition,
      ) async {
    final tableInfo = await db.rawQuery('PRAGMA table_info($table)');
    final exists = tableInfo.any((row) => row['name'] == column);

    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS report_submissions (
          id TEXT PRIMARY KEY,
          event_id TEXT NOT NULL,
          user_id TEXT NOT NULL,
          before_photo_path TEXT,
          after_photo_path TEXT,
          comment TEXT NOT NULL,
          status TEXT NOT NULL,
          admin_comment TEXT,
          created_at TEXT NOT NULL
        )
      ''');
    }

    if (oldVersion < 3) {
      await _safeAddColumn(
        db,
        'point_requests',
        'is_urgent',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _safeAddColumn(
        db,
        'points',
        'is_urgent',
        'INTEGER NOT NULL DEFAULT 0',
      );
    }

    if (oldVersion < 4) {
      await _safeAddColumn(
        db,
        'point_requests',
        'task_scope',
        "TEXT NOT NULL DEFAULT 'individual'",
      );
      await _safeAddColumn(
        db,
        'point_requests',
        'participation_mode',
        "TEXT NOT NULL DEFAULT 'solo'",
      );
      await _safeAddColumn(
        db,
        'point_requests',
        'hazard_level',
        "TEXT NOT NULL DEFAULT 'low'",
      );
      await _safeAddColumn(
        db,
        'point_requests',
        'requires_official_response',
        'INTEGER NOT NULL DEFAULT 0',
      );

      await _safeAddColumn(
        db,
        'points',
        'task_scope',
        "TEXT NOT NULL DEFAULT 'individual'",
      );
      await _safeAddColumn(
        db,
        'points',
        'participation_mode',
        "TEXT NOT NULL DEFAULT 'solo'",
      );
      await _safeAddColumn(
        db,
        'points',
        'hazard_level',
        "TEXT NOT NULL DEFAULT 'low'",
      );
      await _safeAddColumn(
        db,
        'points',
        'requires_official_response',
        'INTEGER NOT NULL DEFAULT 0',
      );

      await _safeAddColumn(
        db,
        'events',
        'access_type',
        "TEXT NOT NULL DEFAULT 'public'",
      );
      await _safeAddColumn(
        db,
        'events',
        'organization_required',
        'INTEGER NOT NULL DEFAULT 0',
      );
    }

    if (oldVersion < 5) {
      await _safeAddColumn(
        db,
        'point_requests',
        'priority',
        "TEXT NOT NULL DEFAULT 'low'",
      );
      await _safeAddColumn(
        db,
        'point_requests',
        'assigned_department',
        "TEXT NOT NULL DEFAULT 'none'",
      );
      await _safeAddColumn(
        db,
        'point_requests',
        'service_status',
        "TEXT NOT NULL DEFAULT 'none'",
      );
    }

    if (oldVersion < 6) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS individual_task_assignments (
          id TEXT PRIMARY KEY,
          point_id TEXT NOT NULL,
          user_id TEXT NOT NULL,
          status TEXT NOT NULL,
          assigned_at TEXT NOT NULL,
          completed_at TEXT
        )
      ''');
    }

    if (oldVersion < 7) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS individual_task_reports (
          id TEXT PRIMARY KEY,
          assignment_id TEXT NOT NULL,
          point_id TEXT NOT NULL,
          user_id TEXT NOT NULL,
          photo_path TEXT,
          comment TEXT NOT NULL,
          status TEXT NOT NULL,
          admin_comment TEXT,
          created_at TEXT NOT NULL
        )
      ''');
    }

    if (oldVersion < 8) {
      await _safeAddColumn(db, 'point_requests', 'before_photo_path', 'TEXT');
      await _safeAddColumn(db, 'point_requests', 'after_photo_path', 'TEXT');
      await _safeAddColumn(
        db,
        'point_requests',
        'preferred_solution',
        "TEXT NOT NULL DEFAULT 'self'",
      );
      await _safeAddColumn(
        db,
        'point_requests',
        'severity',
        "TEXT NOT NULL DEFAULT 'small'",
      );
      await _safeAddColumn(
        db,
        'point_requests',
        'submitted_for_review_at',
        'TEXT',
      );
      await _safeAddColumn(db, 'point_requests', 'reviewed_at', 'TEXT');
      await _safeAddColumn(db, 'point_requests', 'event_id', 'TEXT');
      await _safeAddColumn(
        db,
        'point_requests',
        'resolved_by_user_id',
        'TEXT',
      );

      await db.execute('''
        UPDATE point_requests
        SET before_photo_path = photo_path
        WHERE before_photo_path IS NULL
          AND photo_path IS NOT NULL
      ''');

      await db.execute('''
        UPDATE point_requests
        SET status = 'created'
        WHERE status = 'pending'
      ''');

      await db.execute('''
        UPDATE point_requests
        SET preferred_solution = CASE
          WHEN requires_official_response = 1 OR task_scope = 'service' THEN 'service'
          WHEN task_scope = 'group' THEN 'group'
          ELSE 'self'
        END
      ''');

      await db.execute('''
        UPDATE point_requests
        SET severity = CASE
          WHEN hazard_level = 'high' THEN 'critical'
          WHEN hazard_level = 'medium' THEN 'large'
          WHEN is_urgent = 1 THEN 'medium'
          ELSE 'small'
        END
      ''');
    }

    if (oldVersion < 9) {
      await _safeAddColumn(
        db,
        'events',
        'max_participants',
        'INTEGER NOT NULL DEFAULT 10',
      );
      await _safeAddColumn(
        db,
        'events',
        'reward_points',
        'INTEGER NOT NULL DEFAULT 25',
      );
      await _safeAddColumn(
        db,
        'events',
        'leader_reward_points',
        'INTEGER NOT NULL DEFAULT 40',
      );
      await _safeAddColumn(db, 'events', 'leader_user_id', 'TEXT');
      await _safeAddColumn(
        db,
        'events',
        'duration_minutes',
        'INTEGER NOT NULL DEFAULT 120',
      );
      await _safeAddColumn(db, 'events', 'before_photo_path', 'TEXT');
      await _safeAddColumn(db, 'events', 'after_photo_path', 'TEXT');

      await _safeAddColumn(
        db,
        'participants',
        'role',
        "TEXT NOT NULL DEFAULT 'participant'",
      );
      await _safeAddColumn(
        db,
        'participants',
        'status',
        "TEXT NOT NULL DEFAULT 'joined'",
      );
      await _safeAddColumn(
        db,
        'participants',
        'earned_points',
        'INTEGER NOT NULL DEFAULT 0',
      );

      await db.execute('''
        UPDATE point_requests
        SET status = 'forwarded_to_service'
        WHERE preferred_solution = 'service'
          AND status = 'created'
      ''');
    }

    if (oldVersion < 10) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS user_notifications (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          title TEXT NOT NULL,
          body TEXT NOT NULL,
          type TEXT NOT NULL,
          related_id TEXT,
          is_read INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL
        )
      ''');
    }

    if (oldVersion < 11) {
      await _safeAddColumn(
        db,
        'users',
        'password_hash',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _safeAddColumn(
        db,
        'users',
        'password_salt',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _safeAddColumn(
        db,
        'users',
        'auth_provider',
        "TEXT NOT NULL DEFAULT 'email'",
      );
      await _safeAddColumn(
        db,
        'users',
        'is_active',
        'INTEGER NOT NULL DEFAULT 1',
      );
      await _safeAddColumn(
        db,
        'users',
        'email_verified',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _safeAddColumn(
        db,
        'users',
        'created_at',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _safeAddColumn(
        db,
        'users',
        'updated_at',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _safeAddColumn(db, 'users', 'last_login_at', 'TEXT');

      final now = DateTime.now().toIso8601String();

      await db.execute("""
        UPDATE users
        SET created_at = '$now'
        WHERE created_at IS NULL OR created_at = ''
      """);

      await db.execute("""
        UPDATE users
        SET updated_at = '$now'
        WHERE updated_at IS NULL OR updated_at = ''
      """);

      await db.execute('''
        CREATE TABLE IF NOT EXISTS user_points_history (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          points_delta INTEGER NOT NULL,
          reason TEXT NOT NULL,
          related_id TEXT,
          created_at TEXT NOT NULL
        )
      ''');
    }

    await _createIndexes(db);
  }

  Future<void> close() async {
    final db = await instance.database;
    await db.close();
  }
}