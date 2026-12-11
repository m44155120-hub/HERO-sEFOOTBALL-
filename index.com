<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <meta name="theme-color" content="#0f172a" />
  <title>HERO s FOOTBALL</title>
  <link rel="manifest" href="./manifest.webmanifest" />
  <link rel="icon" type="image/svg+xml" href="./icon.svg" />
  <style>
    * {
      box-sizing: border-box;
      user-select: none;
      -webkit-user-select: none;
      touch-action: manipulation;
    }

    html, body {
      margin: 0;
      padding: 0;
      width: 100%;
      height: 100%;
      background: #0f172a;
      color: #f8fafc;
      font-family: system-ui, -apple-system, sans-serif;
      overflow: hidden;
    }

    .app {
      display: flex;
      flex-direction: column;
      height: 100%;
      width: 100%;
      padding: 12px;
      gap: 10px;
    }

    .topbar {
      display: flex;
      align-items: center;
      justify-content: space-between;
      background: #1e293b;
      padding: 10px 14px;
      border-radius: 14px;
      border: 1px solid rgba(255, 255, 255, 0.08);
    }

    .title {
      font-weight: 800;
      font-size: 16px;
      letter-spacing: 0.5px;
    }

    .stats {
      display: flex;
      gap: 12px;
      font-weight: 700;
      font-size: 14px;
    }

    .badge {
      background: #0f172a;
      padding: 6px 10px;
      border-radius: 10px;
    }

    .btn {
      border: none;
      border-radius: 12px;
      padding: 10px 14px;
      font-weight: 700;
      font-size: 14px;
      cursor: pointer;
      color: #0f172a;
      background: #22c55e;
    }

    .btn.secondary {
      background: #38bdf8;
    }

    .btn.ghost {
      background: #334155;
      color: #f8fafc;
    }

    .stage-wrap {
      position: relative;
      flex: 1;
      min-height: 280px;
      border-radius: 18px;
      overflow: hidden;
      border: 2px solid #334155;
      background: #15803d;
    }

    canvas {
      display: block;
      width: 100%;
      height: 100%;
    }

    .controls {
      display: grid;
      grid-template-columns: repeat(4, 1fr);
      gap: 8px;
    }

    .pad {
      background: #1e293b;
      color: #f8fafc;
      border: 1px solid #475569;
      border-radius: 14px;
      padding: 14px 8px;
      font-size: 18px;
      font-weight: 800;
      cursor: pointer;
    }

    .pad:active {
      transform: scale(0.97);
      background: #22c55e;
      color: #0f172a;
    }
  </style>
</head>
<body>
  <div class="app">
    <div class="topbar">
      <div class="title">⚽ HERO s FOOTBALL</div>
      <div class="stats">
        <div class="badge">الأهداف: <span id="goals">0</span></div>
        <div class="badge">الوقت: <span id="time">60</span>s</div>
      </div>
      <div style="display:flex; gap:8px;">
        <button id="installBtn" class="btn secondary" style="display:none;">تثبيت</button>
        <button id="restartBtn" class="btn ghost">إعادة</button>
      </div>
    </div>

    <div class="stage-wrap">
      <canvas id="gameCanvas"></canvas>
    </div>

    <div class="controls">
      <button class="pad" data-move="up">▲</button>
      <button class="pad" data-move="down">▼</button>
      <button class="pad" data-move="left">◀</button>
      <button class="pad" data-move="right">▶</button>
    </div>
  </div>

  <script>
    const canvas = document.getElementById("gameCanvas");
    const ctx = canvas.getContext("2d");
    const goalsEl = document.getElementById("goals");
    const timeEl = document.getElementById("time");
    const restartBtn = document.getElementById("restartBtn");
    const installBtn = document.getElementById("installBtn");

    let goals = 0;
    let timeLeft = 60;
    let timerId = null;
    const keys = { up: false, down: false, left: false, right: false };

    const player = { x: 140, y: 180, r: 18, speed: 4.2 };
    const ball = { x: 220, y: 180, r: 12, vx: 0, vy: 0 };

    function resizeCanvas() {
      const rect = canvas.parentElement.getBoundingClientRect();
      canvas.width = Math.max(300, Math.floor(rect.width));
      canvas.height = Math.max(220, Math.floor(rect.height));
      resetPositions();
    }

    function resetPositions() {
      player.x = canvas.width * 0.28;
      player.y = canvas.height * 0.5;
      ball.x = canvas.width * 0.42;
      ball.y = canvas.height * 0.5;
      ball.vx = 0;
      ball.vy = 0;
    }

    function resetMatch() {
      goals = 0;
      timeLeft = 60;
      goalsEl.textContent = goals;
      timeEl.textContent = timeLeft;
      resetPositions();
      clearInterval(timerId);
      timerId = setInterval(() => {
        if (timeLeft > 0) {
          timeLeft -= 1;
          timeEl.textContent = timeLeft;
        }
      }, 1000);
    }

    function getGoalRect() {
      const goalW = Math.max(28, canvas.width * 0.06);
      const goalH = Math.min(130, canvas.height * 0.42);
      return {
        x: canvas.width - goalW - 10,
        y: (canvas.height - goalH) / 2,
        w: goalW,
        h: goalH
      };
    }

    function update() {
      let mx = 0;
      let my = 0;
      if (keys.up) my -= 1;
      if (keys.down) my += 1;
      if (keys.left) mx -= 1;
      if (keys.right) mx += 1;

      if (mx !== 0 || my !== 0) {
        const len = Math.hypot(mx, my);
        player.x += (mx / len) * player.speed;
        player.y += (my / len) * player.speed;
      }

      player.x = Math.max(player.r + 12, Math.min(canvas.width - player.r - 12, player.x));
      player.y = Math.max(player.r + 12, Math.min(canvas.height - player.r - 12, player.y));

      const dx = ball.x - player.x;
      const dy = ball.y - player.y;
      const dist = Math.hypot(dx, dy);
      const minDist = player.r + ball.r;

      if (dist > 0 && dist < minDist) {
        const nx = dx / dist;
        const ny = dy / dist;
        ball.x = player.x + nx * (minDist + 1);
        ball.y = player.y + ny * (minDist + 1);
        ball.vx = nx * 7.5;
        ball.vy = ny * 7.5;
      }

      ball.x += ball.vx;
      ball.y += ball.vy;
      ball.vx *= 0.96;
      ball.vy *= 0.96;

      if (ball.y - ball.r < 12) {
        ball.y = 12 + ball.r;
        ball.vy *= -0.8;
      }
      if (ball.y + ball.r > canvas.height - 12) {
        ball.y = canvas.height - 12 - ball.r;
        ball.vy *= -0.8;
      }
      if (ball.x - ball.r < 12) {
        ball.x = 12 + ball.r;
        ball.vx *= -0.8;
      }
      if (ball.x + ball.r > canvas.width - 12) {
        ball.x = canvas.width - 12 - ball.r;
        ball.vx *= -0.8;
      }

      const goal = getGoalRect();
      if (
        ball.x + ball.r > goal.x &&
        ball.y > goal.y &&
        ball.y < goal.y + goal.h
      ) {
        goals += 1;
        goalsEl.textContent = goals;
        resetPositions();
      }
    }

    function drawPitch() {
      ctx.fillStyle = "#15803d";
      ctx.fillRect(0, 0, canvas.width, canvas.height);

      ctx.strokeStyle = "rgba(255, 255, 255, 0.75)";
      ctx.lineWidth = 3;
      ctx.strokeRect(12, 12, canvas.width - 24, canvas.height - 24);

      ctx.beginPath();
      ctx.moveTo(canvas.width / 2, 12);
      ctx.lineTo(canvas.width / 2, canvas.height - 12);
      ctx.stroke();

      ctx.beginPath();
      ctx.arc(canvas.width / 2, canvas.height / 2, Math.min(55, canvas.height * 0.18), 0, Math.PI * 2);
      ctx.stroke();

      const goal = getGoalRect();
      ctx.fillStyle = "rgba(255, 255, 255, 0.22)";
      ctx.fillRect(goal.x, goal.y, goal.w, goal.h);
      ctx.strokeRect(goal.x, goal.y, goal.w, goal.h);
    }

    function draw() {
      drawPitch();

      ctx.beginPath();
      ctx.arc(ball.x, ball.y, ball.r, 0, Math.PI * 2);
      ctx.fillStyle = "#ffffff";
      ctx.fill();
      ctx.lineWidth = 2;
      ctx.strokeStyle = "#0f172a";
      ctx.stroke();

      ctx.beginPath();
      ctx.arc(player.x, player.y, player.r, 0, Math.PI * 2);
      ctx.fillStyle = "#38bdf8";
      ctx.fill();
      ctx.lineWidth = 3;
      ctx.strokeStyle = "#0f172a";
      ctx.stroke();
    }

    function loop() {
      update();
      draw();
      requestAnimationFrame(loop);
    }

    window.addEventListener("keydown", (e) => {
      if (e.key === "ArrowUp" || e.key === "w") keys.up = true;
      if (e.key === "ArrowDown" || e.key === "s") keys.down = true;
      if (e.key === "ArrowLeft" || e.key === "a") keys.left = true;
      if (e.key === "ArrowRight" || e.key === "d") keys.right = true;
    });

    window.addEventListener("keyup", (e) => {
      if (e.key === "ArrowUp" || e.key === "w") keys.up = false;
      if (e.key === "ArrowDown" || e.key === "s") keys.down = false;
      if (e.key === "ArrowLeft" || e.key === "a") keys.left = false;
      if (e.key === "ArrowRight" || e.key === "d") keys.right = false;
    });

    document.querySelectorAll(".pad").forEach((btn) => {
      const dir = btn.dataset.move;
      const setDir = (val) => { keys[dir] = val; };
      btn.addEventListener("pointerdown", () => setDir(true));
      btn.addEventListener("pointerup", () => setDir(false));
      btn.addEventListener("pointerleave", () => setDir(false));
      btn.addEventListener("pointercancel", () => setDir(false));
    });

    restartBtn.addEventListener("click", resetMatch);

    let deferredPrompt = null;
    window.addEventListener("beforeinstallprompt", (e) => {
      e.preventDefault();
      deferredPrompt = e;
      installBtn.style.display = "inline-block";
    });

    installBtn.addEventListener("click", async () => {
      if (!deferredPrompt) return;
      deferredPrompt.prompt();
      await deferredPrompt.userChoice;
      deferredPrompt = null;
      installBtn.style.display = "none";
    });

    if ("serviceWorker" in navigator) {
      window.addEventListener("load", () => {
        navigator.serviceWorker.register("./sw.js").catch(() => {});
      });
    }

    window.addEventListener("resize", resizeCanvas);
    resizeCanvas();
    resetMatch();
    loop();
  </script>
</body>
</html>
