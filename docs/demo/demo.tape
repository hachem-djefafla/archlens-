# archlens demo recording (https://github.com/charmbracelet/vhs)
#
# Re-record (run vhs from INSIDE the demo app, never from this repository):
#   bash docs/demo/setup.sh /path/to/demo_app
#   bash docs/demo/record.sh /path/to/demo_app
#
# The first hidden command kills the shell unless the current folder is the
# demo app, because the script commits and resets git state.
# Every command is followed by `Wait`, which blocks until the prompt is back,
# so slow commands never desynchronise the recording.

Output archlens-demo.mp4
Output archlens-demo.gif

Set Shell "bash"
Set FontSize 20
Set Width 1400
Set Height 860
Set Padding 24
Set Theme "Catppuccin Mocha"
Set TypingSpeed 35ms
Set CursorBlink false
Set WaitTimeout 300s

Hide
Type `[ "$(sed -n 's/^name: //p' pubspec.yaml 2>/dev/null)" = demo_app ] || kill -9 $$` Enter
Type `source .demo_env && git checkout -q feature && git reset -q --hard main && rm -rf .archlens` Enter
Type "export PS1='\[\e[1;36m\]demo_app\[\e[0m\] > ' && clear" Enter
Wait
Show

Type "# A Flutter app: 3 features, shared core code, 9 test files" Enter
Wait
Type "find lib test -name '*.dart' | sort" Enter
Wait
Sleep 4s

Hide
Type "sed -i 's/^}$/\n  Future<void> logout() async {}\n}/' lib/features/auth/data/auth_repository.dart && git commit -qam 'Add logout' && clear" Enter
Wait
Show
Type "# On a branch, we added logout() to the auth repository" Enter
Wait
Type "git --no-pager diff main --stat" Enter
Wait
Sleep 2s

Type "# Which tests does this branch affect?" Enter
Wait
Type "dart run archlens:impact --base main" Enter
Wait
Sleep 4s

Type "clear" Enter
Wait
Type "# The same analysis as a pull request comment" Enter
Wait
Type "dart run archlens:impact --base main --format md 2>/dev/null | head -24" Enter
Wait
Sleep 7s

Type "clear" Enter
Wait
Type "# Run only the affected tests" Enter
Wait
Type "flutter test $(dart run archlens:impact --base main 2>/dev/null) 2>&1 | tail -1" Enter
Wait
Sleep 3s

Hide
Type `sed -i 's/^description: .*/description: "Demo app (changed)"/' pubspec.yaml && git commit -qam 'Touch pubspec' && clear` Enter
Wait
Show
Type "# Now pubspec.yaml changed too: archlens plays safe and runs everything" Enter
Wait
Type "dart run archlens:impact --base main" Enter
Wait
Sleep 5s

Hide
Type "git reset -q --hard main" Enter
Wait
