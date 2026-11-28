#!/bin/sh
# boot-time bisect of the WindowServer posix_spawn errno 2 (ENOENT). Runs as a launchd daemon on the
# booted recovery root and prints short "wsdiag:" lines to the console. Read-only on the root except
# for a copy in /tmp. Interpretation table: docs/notes-windowserver.md, "wsdiag".
exec >/dev/console 2>&1
WS=/System/Library/PrivateFrameworks/SkyLight.framework/Resources/WindowServer
L=/bin/launchctl
echo "wsdiag: start"
# if /tmp is not writable a redirect would fail in sh before anything runs; send output to /dev/null then
O1=/tmp/wsdiag.t1
O2=/tmp/wsdiag.t2
if /bin/sh -c ': > /tmp/wsdiag.probe' 2>/dev/null; then
	echo "wsdiag: /tmp writable"
else
	echo "wsdiag: /tmp NOT writable, T1 and T2 errors go to the console, T2 and T3 will be skipped or fail"
	O1=/dev/null
	O2=/dev/null
fi
/bin/sleep 60
echo "wsdiag: T0 launchd view of the job"
$L print system/com.apple.WindowServer 2>&1 | /usr/bin/grep -E 'state|last exit|spawn type|program|exit|pid|runs|errno' | /usr/bin/head -12
/bin/ls -l $WS /usr/libexec/xpcproxy /usr/lib/dyld 2>&1
/usr/bin/xattr -l $WS 2>&1 | /usr/bin/head -3

# T1: exec the original path straight from sh (no launchd job attributes, no xpcproxy)
echo "wsdiag: T1 direct exec of the original path"
$WS -daemon >$O1 2>/dev/console &
P=$!
/bin/sleep 10
if /bin/kill -0 $P 2>/dev/null; then
	echo "wsdiag: T1 exec ok, process still alive pid=$P"
	/bin/kill $P 2>/dev/null
else
	wait $P
	echo "wsdiag: T1 exited rc=$?"
fi
[ $O1 = /dev/null ] || /usr/bin/head -3 $O1

# T2: exec a plain copy (keeps the embedded signature, drops the decmpfs file)
echo "wsdiag: T2 direct exec of a copy in /tmp"
if /bin/cat $WS > /tmp/ws.copy 2>/tmp/wsdiag.t2cat; then
	/bin/chmod 755 /tmp/ws.copy
	/bin/ls -l /tmp/ws.copy
	/tmp/ws.copy -daemon >$O2 2>/dev/console &
	P=$!
	/bin/sleep 10
	if /bin/kill -0 $P 2>/dev/null; then
		echo "wsdiag: T2 exec ok, process still alive pid=$P"
		/bin/kill $P 2>/dev/null
	else
		wait $P
		echo "wsdiag: T2 exited rc=$?"
	fi
	[ $O2 = /dev/null ] || /usr/bin/head -3 $O2
else
	echo "wsdiag: T2 cat of the binary failed:"
	/usr/bin/head -2 /tmp/wsdiag.t2cat
fi

# T3: the same binary as a plain launchd job, without POSIXSpawnType or MachServices
echo "wsdiag: T3 plain launchd job"
/bin/cat > /tmp/wsdiag.plist <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.anathema.wsdiag.t3</string>
<key>ProgramArguments</key><array><string>$WS</string><string>-daemon</string></array>
<key>RunAtLoad</key><true/>
<key>StandardErrorPath</key><string>/tmp/wsdiag.t3</string>
</dict></plist>
PL
$L load /tmp/wsdiag.plist 2>&1 | /usr/bin/head -3
/bin/sleep 10
$L print system/com.anathema.wsdiag.t3 2>&1 | /usr/bin/grep -E 'state|last exit|errno|pid' | /usr/bin/head -6
/usr/bin/head -3 /tmp/wsdiag.t3 2>&1
$L remove com.anathema.wsdiag.t3 2>&1 | /usr/bin/head -1

# T3b: the same job as the real plist (Interactive spawn type, no MachServices), original binary
echo "wsdiag: T3b launchd job with POSIXSpawnType Interactive"
/bin/cat > /tmp/wsdiag3b.plist <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.anathema.wsdiag.t3b</string>
<key>ProgramArguments</key><array><string>$WS</string><string>-daemon</string></array>
<key>POSIXSpawnType</key><string>Interactive</string>
<key>RunAtLoad</key><true/>
</dict></plist>
PL
$L load /tmp/wsdiag3b.plist 2>&1 | /usr/bin/head -3
/bin/sleep 10
$L print system/com.anathema.wsdiag.t3b 2>&1 | /usr/bin/grep -E 'state|last exit|errno|pid' | /usr/bin/head -6
$L remove com.anathema.wsdiag.t3b 2>&1 | /usr/bin/head -1

# T5: UNTESTED experiment. /usr/local/bin/ws_noconclave is an optional copy of WindowServer re-signed ad hoc
# without com.apple.private.exclaves.conclave-host (see docs/notes-windowserver.md, update 6). Same job as T3b.
if [ -x /usr/local/bin/ws_noconclave ]; then
	echo "wsdiag: T5 launchd job, Interactive, copy without the conclave-host entitlement"
	/usr/bin/sed -e 's|com.anathema.wsdiag.t3b|com.anathema.wsdiag.t5|' -e "s|$WS|/usr/local/bin/ws_noconclave|" /tmp/wsdiag3b.plist > /tmp/wsdiag5.plist
	$L load /tmp/wsdiag5.plist 2>&1 | /usr/bin/head -3
	/bin/sleep 10
	$L print system/com.anathema.wsdiag.t5 2>&1 | /usr/bin/grep -E 'state|last exit|errno|pid' | /usr/bin/head -6
	$L remove com.anathema.wsdiag.t5 2>&1 | /usr/bin/head -1
else
	echo "wsdiag: T5 skipped (no /usr/local/bin/ws_noconclave)"
fi

# T4: kickstart the real job again (timing check; tools/startws.sh does this after 45 s)
echo "wsdiag: T4 kickstart the real job"
$L kickstart -k system/com.apple.WindowServer 2>&1 | /usr/bin/head -3
/bin/sleep 10
$L print system/com.apple.WindowServer 2>&1 | /usr/bin/grep -E 'state|last exit|errno|pid' | /usr/bin/head -6
echo "wsdiag: done"
