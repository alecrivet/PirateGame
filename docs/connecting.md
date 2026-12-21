# Playing with friends over the internet

**Status: waiting for a test between two homes.** Everything has only been tested on one PC so far.

## Test it

1. Send `builds/PirateGame.zip` to a friend, who unzips it. Make it with `powershell -ExecutionPolicy Bypass -File tools/export.ps1`.
2. Both of you start Steam, then `PirateGame.exe`. Windows may warn about an unknown publisher: choose **More info**, then **Run anyway**. Steam shows you as playing "Spacewar", its free test app.
3. The host clicks **Host through Steam**, then **Copy my Steam ID**, and sends it to the friend.
4. The friend pastes it and clicks **Join**.
5. Stay connected for 5 minutes, and note the round-trip time the friend sees.

## If Steam doesn't work

1. Both of you install [Tailscale](https://tailscale.com), which is free for personal use, and the host shares their PC with the friend.
2. The host clicks **Host by address** and sends their Tailscale address, which starts with `100.`.
3. The friend types that address and clicks **Join**.

## Results

| Date | Method | Worked | Round trip | Notes |
|-|-|-|-|-|
| | | | | |
