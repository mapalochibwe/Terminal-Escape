import 'dart:io';
import 'dart:math';
import 'dart:convert';

// ANSI colors
class Colors {
  static const reset = '\x1B[0m';
  static const red = '\x1B[31m';
  static const green = '\x1B[32m';
  static const yellow = '\x1B[33m';
  static const cyan = '\x1B[36m';
  static const magenta = '\x1B[35m';
}

enum Tile { wall, floor, fragment, exit }

class Vec {
  final int x, y;
  Vec(this.x, this.y);
}

class Maze {
  final int width;
  final int height;
  late List<List<Tile>> grid;
  final Random rng;

  Maze(this.width, this.height, this.rng) {
    generate();
  }

  void generate() {
    grid = List.generate(height, (_) => List.filled(width, Tile.wall));
    int sx = 1;
    int sy = 1;
    final stack = <Vec>[];
    grid[sy][sx] = Tile.floor;
    stack.add(Vec(sx, sy));
    final dirs = [Vec(2, 0), Vec(-2, 0), Vec(0, 2), Vec(0, -2)];
    while (stack.isNotEmpty) {
      final cell = stack.last;
      final neighbors = <Vec>[];
      for (var d in dirs) {
        final nx = cell.x + d.x;
        final ny = cell.y + d.y;
        if (nx > 0 && nx < width - 1 && ny > 0 && ny < height - 1) {
          if (grid[ny][nx] == Tile.wall) neighbors.add(Vec(nx, ny));
        }
      }
      if (neighbors.isEmpty) {
        stack.removeLast();
      } else {
        final n = neighbors[rng.nextInt(neighbors.length)];
        grid[(cell.y + n.y) ~/ 2][(cell.x + n.x) ~/ 2] = Tile.floor;
        grid[n.y][n.x] = Tile.floor;
        stack.add(n);
      }
    }
  }

  bool isFloor(int x, int y) {
    if (x < 0 || x >= width || y < 0 || y >= height) return false;
    return grid[y][x] != Tile.wall;
  }

  void placeFragments(int count, Random rng) {
    final empty = <Vec>[];
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        if (grid[y][x] == Tile.floor) empty.add(Vec(x, y));
      }
    }
    empty.shuffle(rng);
    for (int i = 0; i < count && i < empty.length; i++) {
      grid[empty[i].y][empty[i].x] = Tile.fragment;
    }
  }

  Vec randomFloor(Random rng) {
    while (true) {
      final x = rng.nextInt(width);
      final y = rng.nextInt(height);
      if (grid[y][x] == Tile.floor) return Vec(x, y);
    }
  }
}

class Corruption {
  int x, y;
  Corruption(this.x, this.y);

  void chase(int tx, int ty, int pdx, int pdy, Maze maze, bool isPowerUpActive, {int lookAhead = 3}) {
    final w = maze.width;
    final h = maze.height;

    int targetX = tx;
    int targetY = ty;

    if (!isPowerUpActive && (pdx != 0 || pdy != 0)) {
      int testX = tx + (pdx * lookAhead);
      int testY = ty + (pdy * lookAhead);
      
      if (testX > 0 && testX < w - 1 && testY > 0 && testY < h - 1) {
        if (maze.isFloor(testX, testY)) {
          targetX = testX;
          targetY = testY;
        }
      }
    }

    final visited = List.generate(h, (_) => List<bool>.filled(w, false));
    final q = <List<int>>[];
    final parent = List.generate(h, (_) => List<List<int>?>.filled(w, null));
    q.add([x, y]);
    visited[y][x] = true;
    bool found = false;
    final dirs = [
      [1, 0],
      [-1, 0],
      [0, 1],
      [0, -1]
    ];

    while (q.isNotEmpty && !found) {
      final cur = q.removeAt(0);
      final cx = cur[0], cy = cur[1];
      if (cx == targetX && cy == targetY) {
        found = true;
        break;
      }
      for (var d in dirs) {
        final nx = cx + d[0];
        final ny = cy + d[1];
        if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
        if (visited[ny][nx]) continue;
        if (!maze.isFloor(nx, ny)) continue;
        visited[ny][nx] = true;
        parent[ny][nx] = [cx, cy];
        q.add([nx, ny]);
      }
    }

    if (!found) {
      targetX = tx;
      targetY = ty;
      for (var row in visited) row.fillRange(0, w, false);
      for (var row in parent) row.fillRange(0, w, null);
      q.clear();
      q.add([x, y]);
      visited[y][x] = true;

      while (q.isNotEmpty && !found) {
        final cur = q.removeAt(0);
        final cx = cur[0], cy = cur[1];
        if (cx == targetX && cy == targetY) {
          found = true;
          break;
        }
        for (var d in dirs) {
          final nx = cx + d[0];
          final ny = cy + d[1];
          if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
          if (visited[ny][nx]) continue;
          if (!maze.isFloor(nx, ny)) continue;
          visited[ny][nx] = true;
          parent[ny][nx] = [cx, cy];
          q.add([nx, ny]);
        }
      }
    }

    if (!found) {
      final rdirs = dirs.toList()..shuffle(Random());
      for (var d in rdirs) {
        final nx = x + d[0], ny = y + d[1];
        if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
        if (maze.isFloor(nx, ny)) {
          x = nx;
          y = ny;
          return;
        }
      }
      return;
    }

    var cx = targetX, cy = targetY;
    while (true) {
      final p = parent[cy][cx];
      if (p == null) break;
      final px = p[0], py = p[1];
      if (px == x && py == y) {
        x = cx;
        y = cy;
        return;
      }
      cx = px;
      cy = py;
    }
  }
}

class Game {
  int level = 1;
  late Maze maze;
  late Corruption corruption;
  late int playerX, playerY;
  int score = 0;
  int turn = 0;
  final Random rng = Random();
  int fragmentsTarget = 5;
  
  int lastDx = 0;
  int lastDy = 0;

  int totalFragmentsCollected = 0;
  int powerUpTurnsRemaining = 0;
  String currentNotification = "";

  int restructureEveryTurns(int level) => max(6 - level, 3);
  int corruptionStepsPerTurn(int level) => powerUpTurnsRemaining > 0 ? 1 : 1 + (level - 1) ~/ 2;

  Game() {
    _newLevel();
  }

  void drawIntroArt() {
    stdout.write('\x1B[2J\x1B[0;0H');
    print(r"""
████████╗███████╗██████╗ ███╗   ███╗██╗███╗   ██╗ █████╗ ██╗     
╚══██╔══╝██╔════╝██╔══██╗████╗ ████║██║████╗  ██║██╔══██╗██║     
   ██║   █████╗  ██████╔╝██╔████╔██║██║██╔██╗ ██║███████║██║     
   ██║   ██╔══╝  ██╔══██╗██║╚██╔╝██║██║██║╚██╗██║██╔══██║██║     
   ██║   ███████╗██║  ██║██║ ╚═╝ ██║██║██║ ╚████║██║  ██║███████╗
   ╚═╝   ╚══════╝╚═╝  ╚═╝╚═╝     ╚═╝╚═╝╚═╝  ╚═══╝╚═╝  ╚═╝╚══════╝
                    T E R M I N A L   E S C A P E
""");
    print("\nPress ENTER to begin...");
    stdin.readLineSync();
  }

  void _newLevel() {
    final w = 15 + level * 4;
    final h = 9 + level * 3;
    maze = Maze(w | 1, h | 1, rng);
    
    // GUARANTEED SAFE SPAWN FIX: Player always spawns directly on a structural floor tile
    final ent = maze.randomFloor(rng);
    playerX = ent.x;
    playerY = ent.y;
    
    final ex = maze.randomFloor(rng);
    maze.grid[ex.y][ex.x] = Tile.exit;
    
    fragmentsTarget = 4 + level;
    maze.placeFragments(fragmentsTarget, rng);
    
    // Corruption spawns across the board away from player
    corruption = Corruption(maze.randomFloor(rng).x, maze.randomFloor(rng).y);
    
    score = 0;
    turn = 0;
    lastDx = 0;
    lastDy = 0;
    powerUpTurnsRemaining = 0;
    currentNotification = "";
    _levelBanner();
  }

  void _levelBanner() {
    stdout.write('\x1B[2J\x1B[0;0H');
    print("""
${Colors.cyan}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          STARTING LEVEL $level
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${Colors.reset}
""");
    sleep(Duration(milliseconds: 800));
  }

  void draw() {
    stdout.write('\x1B[2J\x1B[0;0H');
    print("${Colors.cyan}--- TERMINAL ESCAPE (Level $level) ---${Colors.reset}");
    print("Collect fragments (◆) and reach the exit (⬦). Corruption (▓) chases you.");
    
    String statusStr = "Score: $score   Total Pickups: $totalFragmentsCollected   Turn: $turn";
    if (powerUpTurnsRemaining > 0) {
      statusStr += "   ${Colors.green}[POWER UP ACTIVE: ${powerUpTurnsRemaining}t]${Colors.reset}";
    } else {
      statusStr += "   Fragments remaining: ${_fragmentsRemaining()}";
    }
    print(statusStr);
    print("Controls: W/A/S/D or Arrow Keys to move, Q to quit, Enter to wait.\n");

    if (currentNotification.isNotEmpty) {
      print(currentNotification);
      currentNotification = ""; 
    } else {
      print(""); 
    }

    print("┌" + "─" * maze.width + "┐");
    for (int y = 0; y < maze.height; y++) {
      final sb = StringBuffer();
      for (int x = 0; x < maze.width; x++) {
        if (x == playerX && y == playerY) {
          sb.write("${Colors.green}Ω${Colors.reset}");
        } else if (x == corruption.x && y == corruption.y) {
          sb.write("${Colors.red}▓${Colors.reset}");
        } else {
          final t = maze.grid[y][x];
          if (t == Tile.wall) sb.write('#');
          else if (t == Tile.floor) sb.write(' ');
          else if (t == Tile.fragment) sb.write("${Colors.yellow}◆${Colors.reset}");
          else if (t == Tile.exit) sb.write("${Colors.magenta}⬦${Colors.reset}");
        }
      }
      print("│${sb.toString()}│");
    }
    print("└" + "─" * maze.width + "┘\n");
  }

  int _fragmentsRemaining() {
    int c = 0;
    for (var row in maze.grid) for (var t in row) if (t == Tile.fragment) c++;
    return c;
  }

  void _collectAtPlayer() {
    if (maze.grid[playerY][playerX] == Tile.fragment) {
      maze.grid[playerY][playerX] = Tile.floor;
      score++;
      totalFragmentsCollected++; 
      
      currentNotification = "${Colors.green}★ GREAT JOB! ★ Shard intercepted. Powering up system core (+3 Turns Overdrive)${Colors.reset}";
      powerUpTurnsRemaining = 3; 
      
    } else if (maze.grid[playerY][playerX] == Tile.exit) {
      final remaining = _fragmentsRemaining();
      if (remaining <= 0) {
        print("${Colors.green}You reached the exit and cleared the level!${Colors.reset}");
        level++;
        _newLevel();
      } else {
        currentNotification = "${Colors.cyan}⚠ Exit locked — collect all fragments first (${remaining} left).${Colors.reset}";
      }
    }
  }

  void _movePlayer(String dir) {
    int nx = playerX, ny = playerY;
    int dx = 0, dy = 0;

    switch (dir) {
      case 'w': ny--; dy = -1; break;
      case 's': ny++; dy = 1; break;
      case 'a': nx--; dx = -1; break;
      case 'd': nx++; dx = 1; break;
    }
    
    if (nx < 0 || nx >= maze.width || ny < 0 || ny >= maze.height) return;
    
    final targetTile = maze.grid[ny][nx];
    if (targetTile == Tile.wall) {
      return; 
    }
    
    lastDx = dx;
    lastDy = dy;
    playerX = nx;
    playerY = ny;
    
    _collectAtPlayer();
  }

  void _corruptionStepMultiple(int steps) {
    bool isPowerActive = powerUpTurnsRemaining > 0;
    for (int i = 0; i < steps; i++) {
      corruption.chase(playerX, playerY, lastDx, lastDy, maze, isPowerActive);
    }
  }

  void _restructureMaze() {
    final oldPlayerPos = Vec(playerX, playerY);
    final oldFragments = <Vec>[];
    for (int y = 0; y < maze.height; y++) for (int x = 0; x < maze.width; x++)
      if (maze.grid[y][x] == Tile.fragment) oldFragments.add(Vec(x, y));
    final newMaze = Maze(maze.width, maze.height, rng);
    final ex = newMaze.randomFloor(rng);
    newMaze.grid[ex.y][ex.x] = Tile.exit;
    newMaze.placeFragments(oldFragments.length, rng);
    maze = newMaze;
    final px = _nearestFloorTo(oldPlayerPos.x, oldPlayerPos.y, maze) ?? maze.randomFloor(rng);
    playerX = px.x;
    playerY = px.y;
    final cor = maze.randomFloor(rng);
    corruption.x = cor.x;
    corruption.y = cor.y;
    currentNotification = "${Colors.cyan}⚄ System structurally shifted! The maze has transformed.${Colors.reset}";
  }

  Vec? _nearestFloorTo(int ox, int oy, Maze m) {
    final visited = List.generate(m.height, (_) => List<bool>.filled(m.width, false));
    final q = <Vec>[];
    q.add(Vec(ox, oy));
    visited[oy.clamp(0, m.height - 1)][ox.clamp(0, m.width - 1)] = true;
    while (q.isNotEmpty) {
      final v = q.removeAt(0);
      if (m.isFloor(v.x, v.y)) return v;
      final dirs = [
        [1, 0],
        [-1, 0],
        [0, 1],
        [0, -1]
      ];
      for (var d in dirs) {
        final nx = v.x + d[0], ny = v.y + d[1];
        if (nx < 0 || nx >= m.width || ny < 0 || ny >= m.height) continue;
        if (visited[ny][nx]) continue;
        visited[ny][nx] = true;
        q.add(Vec(nx, ny));
      }
    }
    return null;
  }

  void _gameOverScreen() {
    stdout.write('\x1B[2J\x1B[0;0H');
    print(r"""
 ██████╗  █████╗ ███╗   ███╗███████╗     ██████╗ ██╗   ██╗███████╗██████╗ 
██╔════╝ ██╔══██╗████╗ ████║██╔════╝    ██╔═══██╗██║   ██║██╔════╝██╔══██╗
██║  ███╗███████║██╔████╔██║█████╗      ██║   ██║██║   ██║█████╗  ██████╔╝
██║   ██║██╔══██║██║╚██╔╝██║██╔══╝      ██║   ██║██║   ██║██╔══╝  ██╔══██╗
╚██████╔╝██║  ██║██║ ╚═╝ ██║███████╗    ╚██████╔╝╚██████╔╝███████╗██║  ██║
 ╚═════╝ ╚═╝  ╚═╝╚═╝     ╚═╝╚══════╝     ╚═════╝  ╚═════╝╚══════╝╚═╝  ╚═╝
                    G A M E   O V E R
""");
    print("\nFinal Score: $score | Total Diamonds Harvested: $totalFragmentsCollected");
    print("Thanks for playing. Press ENTER to quit.");
    stdin.readLineSync();
  }

  void run() {
    while (true) {
      draw();
      stdout.write("Move (W/A/S/D or Arrows), or Q to quit: ");
      final raw = stdin.readLineSync(encoding: utf8);
      if (raw == null) return;
      
      String cmd = raw.trim().toLowerCase();
      String action = '';

      if (cmd.contains('\x1B[')) {
        if (cmd.endsWith('a')) action = 'w';
        if (cmd.endsWith('b')) action = 's';
        if (cmd.endsWith('c')) action = 'd';
        if (cmd.endsWith('d')) action = 'a';
      } else if (cmd.isNotEmpty) {
        action = cmd[0];
      }

      if (action == 'q') {
        print("Quitting. Goodbye.");
        return;
      } else if (action == '') {
        lastDx = 0;
        lastDy = 0;
      } else if (['w', 'a', 's', 'd'].contains(action)) {
        _movePlayer(action);
      } else {
        print("Unknown command. Use W/A/S/D, Arrows, or Q.");
        continue;
      }

      if (powerUpTurnsRemaining > 0) {
        powerUpTurnsRemaining--;
      }

      turn++;
      _corruptionStepMultiple(corruptionStepsPerTurn(level));
      if (corruption.x == playerX && corruption.y == playerY) {
        draw();
        print("${Colors.red}The corruption caught you. Game over.${Colors.reset}");
        _gameOverScreen();
        return;
      }
      if (turn % restructureEveryTurns(level) == 0) _restructureMaze();
    }
  }
}

void main() {
  stdout.encoding = utf8;
  final game = Game();
  game.drawIntroArt();
  game.run();
}