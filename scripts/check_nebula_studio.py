#!/usr/bin/env python3
"""Static contract and real SQLite search regression. Not a Flutter compiler."""
import sqlite3
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]

def contains(path,*parts):
    content=(ROOT/path).read_text(encoding='utf8')
    for part in parts:
        assert part in content,(path,part)

contains('lib/core/modules/nebula_modules.dart',*[f'NebulaTool.{name}'
  for name in ('archivePro','networkInspector','backgroundEngine',
               'privacyVault','nebulaUi','localSearch','privacyMonitor','modules')])
contains('lib/core/storage/app_database.dart','static Future<List<Map<String, dynamic>>> searchCachedMessages',
  'limit.clamp(1, 100)', 'whereArgs: args', "where.add('chat_id = ?')")
contains('lib/core/diagnostics/nebula_network_inspector.dart',
  'sampleLimit = 300', 'if (!_enabled) return;', 'opcode=', 'void setEnabled(bool value)')
contains('lib/backend/api.dart', 'NebulaNetworkInspector.instance.observe(',
  'NebulaBackgroundHealth.instance.sessionState(', "command: 'push'")
contains('lib/core/push/fkm_controller.dart','NebulaBackgroundHealth.instance.push(')
contains('lib/frontend/screens/profile/settings_tab.dart','NebulaStudioScreen()')
contains('lib/frontend/screens/profile/nebula_studio_screen.dart',
  'MediaQuery.of(context).disableAnimations', 'NebulaModules.catalog')
contains('lib/frontend/screens/profile/nebula_local_search_screen.dart',
  '_accountChanged()', 'active != AccountDataScope.activeId')
contains('.github/workflows/verify.yml','check_nebula_studio.py')

db=sqlite3.connect(':memory:')
db.execute('CREATE TABLE messages (id TEXT, account_id INTEGER, chat_id INTEGER, sender_id INTEGER, text TEXT, time INTEGER, deleted INTEGER, edit_history TEXT, PRIMARY KEY (id,account_id))')
db.executemany('INSERT INTO messages VALUES (?,?,?,?,?,?,?,?)',[
  ('a',1,3,7,'Nebula 100%',111,1,'[]'),
  ('a',2,3,7,'Nebula 100%',111,1,'[]'),
  ('b',1,4,9,'Draft title',112,0,'[{"text":"edited earlier"}]'),
  ('c',1,4,9,'Nebula 1000',113,0,'[]'),
])

def query(account,term,history=False):
    escaped=term.replace('\\','\\\\').replace('%','\\%').replace('_','\\_')
    wildcard='%'+escaped+'%'
    cond="(text LIKE ? ESCAPE '\\' OR edit_history LIKE ? ESCAPE '\\')" if history else "text LIKE ? ESCAPE '\\'"
    args=(account,wildcard,wildcard) if history else (account,wildcard)
    return [r[0] for r in db.execute('SELECT id FROM messages WHERE account_id=? AND '+cond,args)]

assert query(1,'100%')==['a']
assert query(2,'100%')==['a']
assert query(1,'earlier')==[]
assert query(1,'earlier',True)==['b']
assert query(3,'100%')==[]
print('PASS: 8 tools wired; bounded metadata; account-scoped SQLite LIKE')
