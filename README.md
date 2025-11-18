# 🎲 Tokenized Board Game Pieces

A Clarity smart contract that creates NFT-based board game pieces for exclusive online gaming sessions.

## 🎯 Overview

Each board game piece is tokenized as an NFT. Players must own the required game pieces to participate in online gaming sessions, creating a unique play-to-own economy.

## 🚀 Features

- 🎨 **Mint Game Pieces**: Create unique NFT game pieces with customizable types and colors
- 🔄 **Transfer Pieces**: Trade pieces between players  
- 🎮 **Game Sessions**: Create and manage multiplayer gaming sessions
- 🔐 **Ownership Verification**: Automatic validation of piece ownership for session entry
- 👥 **Player Management**: Join/leave sessions with real-time player tracking

## 📋 Contract Functions

### Public Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `mint-piece` | Create a new game piece NFT | `piece-type`, `color`, `game-type` |
| `transfer-piece` | Transfer piece to another player | `piece-id`, `recipient` |
| `create-game-session` | Start a new gaming session | `game-type`, `max-players` |
| `join-game-session` | Join an existing session | `session-id` |
| `leave-game-session` | Leave a gaming session | `session-id` |
| `end-game-session` | End session (creator only) | `session-id` |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-piece-owner` | Get owner of a piece |
| `get-piece-metadata` | Get piece details |
| `get-session-info` | Get session information |
| `get-player-pieces` | Get all pieces owned by player |
| `can-play-game` | Check if player can join game type |

## 🛠️ Usage Examples

### Mint a Chess Piece
```clarity
(contract-call? .Tokenized-Board-Game-Pieces mint-piece "king" "white" "chess")
```

### Create a Chess Game Session
```clarity
(contract-call? .Tokenized-Board-Game-Pieces create-game-session "chess" u2)
```

### Join a Game Session
```clarity
(contract-call? .Tokenized-Board-Game-Pieces join-game-session u1)
```

### Transfer a Piece
```clarity
(contract-call? .Tokenized-Board-Game-Pieces transfer-piece u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## 🎲 Game Types Supported

- ♟️ **Chess** - Strategic board game pieces
- 🎯 **Checkers** - Classic board game pieces  
- 🎲 **Custom** - Create your own game types

## 🔧 Development Setup

1. **Install Clarinet**:
   ```bash
   npm install -g @hirosystems/clarinet-cli
   ```

2. **Clone and Setup**:
   ```bash
   git clone <repository-url>
   cd Tokenized-Board-Game-Pieces
   clarinet check
   ```

3. **Run Tests**:
   ```bash
   clarinet test
   ```

4. **Deploy Locally**:
   ```bash
   clarinet integrate
   ```

## 📊 Data Structures

- **Game Pieces**: NFTs with metadata (type, color, game-type, creation time)
- **Game Sessions**: Multi-player sessions with creator, type, player limits, and status
- **Player Registry**: Tracks piece ownership and session participation

## 🔒 Security Features

- ✅ Ownership verification for all piece operations
- ✅ Session creator permissions for ending games
- ✅ Maximum player limits enforcement
- ✅ Duplicate participation prevention
- ✅ Required piece ownership validation

## 🎨 Piece Types

Common piece types include:
- `"king"`, `"queen"`, `"rook"`, `"bishop"`, `"knight"`, `"pawn"` (Chess)
- `"regular"`, `"king"` (Checkers)
- Custom types for your own games

## 📝 License

MIT License - Feel free to modify and distribute.

---

*Built with Clarity smart contracts on the Stacks blockchain* 🚀
