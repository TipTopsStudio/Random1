# The whole launcher window against a stand-in for GitHub and a real matchmaking server: bash launcher/Tests/window.sh
cd "$(dirname "$0")/../.."; W=$(cygpath -m "$PWD"); G="/d/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
O=build/launcher/window; rm -rf $O; mkdir -p $O/hub $O/src $O/acc; B=build/launcher/bin; P=${PORT:-28795}
dotnet build launcher/App -c Release -v q -p:Shots=true -p:BaseOutputPath=$W/build/launcher/shots/ -p:BaseIntermediateOutputPath=$W/build/launcher/shots-obj/ 2>&1 | grep -E "error" | sort -u
echo 'class P{static void Main(){System.Threading.Thread.Sleep(4000);}}' > $O/src/p.cs
/c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe -nologo -target:winexe "-out:$(cygpath -w $O/src/RMW.exe)" "$(cygpath -w $O/src/p.cs)"
python - $O/src <<'P'
import os,sys,random
d=sys.argv[1]; b=random.Random(1).randbytes(44<<20)
open(d+'/data.bin','wb').write(b); open(d+'/notes.txt','w').write("Bots can hit you while you lie down\nEverything the killer used shows up in the killcam\nNo more freezes the first time you fire an RPG or pull out a killstreak\nFind Game now waits 45 seconds between matches\n")
P
$B/Pack/Release/net48/Pack.exe out=$O/hub/v1.0.0 version=1.0.0 notes=$O/src/notes.txt $O/src/RMW.exe $O/src/data.bin
python -c "
p='$O/src/data.bin'; b=open(p,'rb').read(); open(p,'wb').write(b[:9000000]+b'new'+b[9000000:])"
$B/Pack/Release/net48/Pack.exe out=$O/hub/v1.0.1 version=1.0.1 before=$O/hub/v1.0.0/manifest.gz notes=$O/src/notes.txt $O/src/RMW.exe $O/src/data.bin
python launcher/Tests/hub.py $((P+1)) $O/hub $O/release-now & h=$!
"$G" --headless --log-file build/window_server.log -- --lobby-relay --lobby-port=$P --accounts=$W/$O/acc >/dev/null 2>&1 & s=$!
sleep 4
timeout 100 build/launcher/shots/Release/net48/RMWLauncher.exe "$(cygpath -w $PWD/$O)" http://127.0.0.1:$((P+1))/o/r ws://127.0.0.1:$P
kill $h $s; cat $O/result.txt; echo; tail -5 $O/home/launcher.log 2>/dev/null; ls $O/*.png
