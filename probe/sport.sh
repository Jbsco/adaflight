#!/bin/bash
# sport.sh OUT: the vector program with the core as a board image has it, linked as one unit, printing each SmartPort row that differs.
set -u
out=$1; mkdir -p "$out"
( cd tests && alr -n toolchain --select gnat_native=16.1.0 ) || exit 2
sed -i 's/^adaflight_core = "validation"/adaflight_core = "release"/' tests/alire.toml
sed -i "s|^   package Binder is|   package Linker is\n      for Default_Switches (\"Ada\") use (\"-flto\", \"-flto-partition=one\", \"-Os\");\n   end Linker;\n\n   package Binder is|" tests/adaflight_tests.gpr
python3 -I - <<'PY'
p = "tests/src/vector_check.adb"
s = open(p).read()
old = '            Record_Bytes (Name & ".tx", Hex_Bytes (74), O.Tx (0 .. O.Count - 1));\n         end;\n      elsif Name = "sportmsp" then'
assert s.count(old) == 1
new = '''            declare
               Want : constant Byte_Array := Hex_Bytes (74);
               Got  : constant Byte_Array := O.Tx (0 .. O.Count - 1);
            begin
               SP_Row := SP_Row + 1;
               if Want /= Got then
                  Put ("ROW" & SP_Row'Image & " " & Name & " id" & O.Written.Value_Id'Image & " frame" & O.Written.Frame_Id'Image
                       & " msp " & O.MSP_Request'Image & " consumed " & Str (70) & " want");
                  for B of Want loop
                     Put (B'Image);
                  end loop;
                  Put (" got");
                  for B of Got loop
                     Put (B'Image);
                  end loop;
                  Put (" data" & O.Written.Data'Image);
                  New_Line;
               end if;
            end;
''' + old
s = s.replace(old, new)
s = s.replace("   SP_ESC     : Boolean := False;\n", "   SP_ESC     : Boolean := False;\n   SP_Row     : Natural := 0;\n", 1)
open(p, "w").write(s)
PY
cd tests && alr -n build > "$out/build.log" 2>&1 || { tail -n 30 "$out/build.log"; exit 1; }
ulimit -s 65536
./bin/vector_check vectors > "$out/check.log" 2>&1; echo "vector_check exit $?"
grep '^ROW' "$out/check.log" | head -n 60 | cut -c1-260
cp bin/vector_check "$out/vector_check"
sudo -n apt-get install -y -qq valgrind > /dev/null 2>&1
# Only the SmartPort rows, with where each unset value came from.
mkdir -p "$out/one"
for f in vectors/*.csv; do case $f in */sport.csv) cat "$f" > "$out/one/${f##*/}" ;; *) : > "$out/one/${f##*/}" ;; esac; done
timeout 1500 valgrind --max-stackframe=100000000 --main-stacksize=67108864 --track-origins=yes --num-callers=8 --error-limit=no \
  ./bin/vector_check "$out/one" > "$out/valgrind.log" 2>&1; echo "valgrind exit $?"
grep -c '^==' "$out/valgrind.log"; grep -A 22 'ninitialised' "$out/valgrind.log" | head -n 90 | cut -c1-200
