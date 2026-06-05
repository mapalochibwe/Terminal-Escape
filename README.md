# 🕹️ Terminal Escape (Pixel Chase)

[![Language](https://img.shields.io/badge/Language-Dart%203.x-blue.svg)](https://dart.dev)
[![Environment](https://img.shields.io/badge/Environment-CLI%20%2F%20Terminal-orange.svg)]()
[![Architecture](https://img.shields.io/badge/Architecture-State--Driven-success.svg)]()

An ultra-lightweight, high-performance procedural maze escape game engineered entirely in native Dart. Designed as an algorithmic proof-of-concept, this project strips away heavy graphical user interfaces to showcase raw state manipulation, real-time input loops, and deterministic enemy hunting matrices executing directly inside the command-line buffer.

---

## 🎯 Core Features

* **Procedural Level Generation:** Every stage dynamically constructs a unique maze matrix utilizing a randomized, stack-based backtracking algorithm. No pre-baked maps.
* **Predictive Enemy Vector Matrix:** The adversarial entity ("The Corruption") doesn't just blindly follow the player—it calculates look-ahead vectors based on the player's last heading to actively project and intercept movement paths.
* **Dynamic Overdrive Mechanics:** Intercepting system fragments (`◆`) modifies the core loop state in real time, throttling enemy velocity down to a baseline and blinding its predictive target tracing engine for a balanced 3-turn window.
* **Persistent Run Analytics:** Features a persistent tracking matrix that aggregates absolute lifetime statistics across procedural layout updates, eliminating score resets during level transitions.

---

## 🛠️ Technological Architecture

This engine is built entirely from scratch with zero external dependencies:

* **Core Engine Runtime:** Written in **Dart (Core SDK)**, utilizing strict type safety and native `dart:io` synchronous stream listeners to handle low-latency asynchronous keyboard input loops.
* **Zero-Overhead Rendering:** Utilizes standard **ANSI Escape Sequences** to perform low-level console buffer manipulation, cursor positioning (`\x1B[0;0H`), terminal screen clearing (`\x1B[2J`), and dynamic color mapping on the fly.
* **Algorithms Featured:**
    * *Procedural Engine:* Depth-First Search (DFS) via stack-based cell backtracking.
    * *AI Pathfinding:* Breadth-First Search (BFS) graph-traversal matrix mapping.

---

## 🕹️ System Entity Key

```text
┌──────────────┐
│  Ω  Player   │  -> Controlled via W/A/S/D or Arrow Keys
│  ▓  Enemy    │  -> The Corruption (Chases using predictive BFS logic)
│  ◆  Fragment │  -> Yields score increments and triggers Overdrive turns
│  ⬦  Exit     │  -> Unlocks dynamically only after fragments = 0
└──────────────┘
