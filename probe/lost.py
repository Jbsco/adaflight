import os, socket, subprocess, sys, tempfile, time

server, gap = sys.argv[1], int(sys.argv[2]) / 1e6
with tempfile.TemporaryDirectory() as folder:
    name = os.path.join(folder, "sock")
    process = subprocess.Popen([server, "-j", "4", "--socket", name])
    while not os.path.exists(name):
        time.sleep(0.01)
    client = socket.socket(socket.AF_UNIX)
    client.connect(name)
    lost = 0
    for i in range(50):
        run, interrupt = f"run;t{i};0;0;sleep;20\n".encode(), f"interrupt;t{i}\n".encode()
        if gap == 0:
            client.sendall(run + interrupt)
        else:
            client.sendall(run)
            time.sleep(gap)
            client.sendall(interrupt)
        time.sleep(0.5)
        if subprocess.run(["pkill", "-P", str(process.pid), "sleep"]).returncode == 0:
            lost += 1
    process.kill()
print(f"{lost} of 50 interrupts lost, sent {gap * 1e6:.0f} us after the request")
