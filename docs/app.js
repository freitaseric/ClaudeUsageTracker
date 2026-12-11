(() => {
  'use strict';

  const prefersReducedMotion = () =>
    window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* --------------------------------------------------------------------------
     1. Header Scroll Fallback (when animation-timeline: scroll() is absent)
     -------------------------------------------------------------------------- */
  const siteHeader = document.getElementById('site-header');
  const syncHeaderScroll = () => {
    if (!siteHeader) return;
    siteHeader.classList.toggle('is-scrolled', window.scrollY > 24);
  };
  window.addEventListener('scroll', syncHeaderScroll, { passive: true });
  syncHeaderScroll();

  /* --------------------------------------------------------------------------
     2. Adaptive 3-State Theme Switcher + View Transition Radial Wipe
     -------------------------------------------------------------------------- */
  const themeRadios = document.querySelectorAll('input[name="theme-mode"]');
  const colorSchemeMeta = document.querySelector('meta[name="color-scheme"]');
  const THEME_KEY = 'claude-usage-theme';

  const applyTheme = (mode) => {
    const root = document.documentElement;
    if (mode === 'light' || mode === 'dark') {
      root.dataset.theme = mode;
      if (colorSchemeMeta) colorSchemeMeta.content = mode;
    } else {
      delete root.dataset.theme;
      if (colorSchemeMeta) colorSchemeMeta.content = 'light dark';
    }
    try {
      localStorage.setItem(THEME_KEY, mode);
    } catch (_) {
      /* ignore storage errors in restricted contexts */
    }
  };

  try {
    const saved = localStorage.getItem(THEME_KEY);
    if (saved === 'light' || saved === 'dark' || saved === 'auto') {
      applyTheme(saved);
      themeRadios.forEach((r) => {
        r.checked = r.value === saved;
      });
    }
  } catch (_) {
    /* ignore */
  }

  themeRadios.forEach((radio) => {
    radio.addEventListener('change', (event) => {
      const mode = event.target.value;
      const rect = event.target.parentElement?.getBoundingClientRect();
      if (rect) {
        const x = `${Math.round(rect.left + rect.width / 2)}px`;
        const y = `${Math.round(rect.top + rect.height / 2)}px`;
        document.documentElement.style.setProperty('--vt-x', x);
        document.documentElement.style.setProperty('--vt-y', y);
      }

      if (document.startViewTransition && !prefersReducedMotion()) {
        document.documentElement.classList.add('is-theme-transitioning');
        const vt = document.startViewTransition(() => applyTheme(mode));
        vt.finished.finally(() => {
          document.documentElement.classList.remove('is-theme-transitioning');
        });
      } else {
        applyTheme(mode);
      }
    });
  });

  /* --------------------------------------------------------------------------
     3. Atmospheric Hero Canvas (Pauses automatically when off-screen/hidden)
     -------------------------------------------------------------------------- */
  const canvas = document.getElementById('hero-aurora');
  if (canvas) {
    const ctx = canvas.getContext('2d');
    let animId = 0;
    let isHeroVisible = true;
    let phase = 0;

    const resizeCanvas = () => {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const rect = canvas.getBoundingClientRect();
      canvas.width = Math.max(1, Math.floor(rect.width * dpr));
      canvas.height = Math.max(1, Math.floor(rect.height * dpr));
    };

    const drawFrame = () => {
      if (!ctx) return;
      const w = canvas.width;
      const h = canvas.height;
      ctx.clearRect(0, 0, w, h);

      const blobs = [
        { x: w * (0.28 + Math.sin(phase * 0.7) * 0.08), y: h * 0.24, r: w * 0.34, color: 'rgba(79, 117, 255, 0.14)' },
        { x: w * (0.72 + Math.cos(phase * 0.5) * 0.07), y: h * 0.30, r: w * 0.30, color: 'rgba(240, 136, 71, 0.14)' },
        { x: w * 0.50, y: h * (0.48 + Math.sin(phase * 0.4) * 0.05), r: w * 0.28, color: 'rgba(52, 211, 153, 0.07)' }
      ];

      blobs.forEach((b) => {
        const grad = ctx.createRadialGradient(b.x, b.y, 0, b.x, b.y, b.r);
        grad.addColorStop(0, b.color);
        grad.addColorStop(1, 'rgba(0, 0, 0, 0)');
        ctx.fillStyle = grad;
        ctx.beginPath();
        ctx.arc(b.x, b.y, b.r, 0, Math.PI * 2);
        ctx.fill();
      });
    };

    const loop = () => {
      if (!isHeroVisible || document.hidden || prefersReducedMotion()) {
        animId = 0;
        return;
      }
      phase += 0.012;
      drawFrame();
      animId = requestAnimationFrame(loop);
    };

    const startOrStop = () => {
      if (isHeroVisible && !document.hidden && !prefersReducedMotion()) {
        if (!animId) animId = requestAnimationFrame(loop);
      } else {
        if (animId) cancelAnimationFrame(animId);
        animId = 0;
        drawFrame();
      }
    };

    resizeCanvas();
    drawFrame();
    window.addEventListener('resize', () => {
      resizeCanvas();
      drawFrame();
    }, { passive: true });

    const heroObserver = new IntersectionObserver((entries) => {
      isHeroVisible = entries[0]?.isIntersecting ?? true;
      startOrStop();
    }, { threshold: 0.02 });
    heroObserver.observe(canvas);
    document.addEventListener('visibilitychange', startOrStop);
    startOrStop();
  }

  /* --------------------------------------------------------------------------
     4. Interactive macOS Menu Bar & ContentView Simulator
     -------------------------------------------------------------------------- */
  const I18N = {
    pt: {
      updated: 'Última atualização',
      session: 'Sessão atual',
      weekly: 'Esta semana',
      resetsIn: (t) => `Reinicia em ${t}`,
      eta: (t) => `No ritmo atual, atinge o limite em ~${t}`,
      expiredBanner: 'Sua sessão no Claude expirou. Entre novamente para continuar atualizando.',
      connect: 'Conectar Claude',
      loginToggle: 'Iniciar no login',
      connected: 'Conectado',
      expiredStatus: 'Sessão expirada',
      updating: 'Atualizando',
      toast80Title: 'Limite de sessão em 80%',
      toast80Msg: 'Sua janela de cinco horas cruzou 80% de utilização.',
      toast95Title: 'Limite crítico em 95%',
      toast95Msg: 'Restam poucos minutos antes de atingir 100% na sessão.',
      toastResetTitle: 'Sessão reiniciada',
      toastResetMsg: 'A sessão foi reiniciada. Seu limite está disponível novamente.',
      ctxOpen: 'Abrir painel',
      ctxHide: 'Ocultar painel',
      ctxRefresh: 'Atualizar agora',
      ctxConnect: 'Conectar Claude',
      ctxSettings: 'Ajustes…',
      ctxQuit: 'Sair do Claude Usage',
      nowAxis: 'Agora'
    },
    en: {
      updated: 'Last updated',
      session: 'Current session',
      weekly: 'This week',
      resetsIn: (t) => `Resets in ${t}`,
      eta: (t) => `At the current pace, you'll hit the limit in ~${t}`,
      expiredBanner: 'Your Claude session expired. Sign in again to keep updating.',
      connect: 'Connect Claude',
      loginToggle: 'Launch at login',
      connected: 'Connected',
      expiredStatus: 'Session expired',
      updating: 'Updating',
      toast80Title: 'Session usage at 80%',
      toast80Msg: 'Your 5-hour rolling window crossed 80% utilization.',
      toast95Title: 'Critical usage at 95%',
      toast95Msg: 'Very little capacity remains before hitting 100%.',
      toastResetTitle: 'Session reset',
      toastResetMsg: 'The session was reset. Your limit is available again.',
      ctxOpen: 'Open panel',
      ctxHide: 'Hide panel',
      ctxRefresh: 'Refresh now',
      ctxConnect: 'Connect Claude',
      ctxSettings: 'Settings…',
      ctxQuit: 'Quit Claude Usage',
      nowAxis: 'Now'
    }
  };

  const SCENARIOS = {
    light: { session: 42, weekly: 54, sessionReset: '3h 18min', weeklyReset: '3d 14h', eta: null, expired: false },
    intense: { session: 76, weekly: 74, sessionReset: '2h 44min', weeklyReset: '2d 19h', eta: '1h 12min', expired: false },
    critical: { session: 94, weekly: 88, sessionReset: '1h 52min', weeklyReset: '1d 08h', eta: '18min', expired: false },
    expired: { session: 42, weekly: 68, sessionReset: '3h 18min', weeklyReset: '3d 14h', eta: null, expired: true }
  };

  const simState = {
    lang: 'pt',
    session: 42,
    weekly: 54,
    sessionReset: '3h 18min',
    weeklyReset: '3d 14h',
    eta: null,
    expired: false,
    popoverOpen: true,
    prevSession: 42,
    toastTimer: 0
  };

  const el = {
    heroInlineArc: document.getElementById('hero-inline-arc'),
    heroInlinePct: document.getElementById('hero-inline-pct'),
    menubarPct: document.getElementById('menubar-pct'),
    menubarTrigger: document.getElementById('status-item-trigger'),
    slider: document.getElementById('session-slider'),
    sliderOut: document.getElementById('slider-output'),
    togglePct: document.getElementById('toggle-menubar-pct'),
    simPopover: document.getElementById('sim-popover'),
    refreshBtn: document.getElementById('sim-refresh-btn'),
    updatedLabel: document.getElementById('pop-updated-label'),
    updatedTime: document.getElementById('pop-updated-time'),
    sessionLabel: document.getElementById('pop-session-label'),
    sessionPct: document.getElementById('pop-session-pct'),
    sessionBarWrap: document.getElementById('pop-session-bar-wrap'),
    sessionFill: document.getElementById('pop-session-fill'),
    sessionReset: document.getElementById('pop-session-reset'),
    sessionEta: document.getElementById('pop-session-eta'),
    weeklyLabel: document.getElementById('pop-weekly-label'),
    weeklyPct: document.getElementById('pop-weekly-pct'),
    weeklyBarWrap: document.getElementById('pop-weekly-bar-wrap'),
    weeklyFill: document.getElementById('pop-weekly-fill'),
    weeklyReset: document.getElementById('pop-weekly-reset'),
    weeklyEta: document.getElementById('pop-weekly-eta'),
    chartArea: document.getElementById('sim-chart-area'),
    chartLine: document.getElementById('sim-chart-line'),
    chartDot: document.getElementById('sim-chart-dot'),
    expiredBanner: document.getElementById('pop-expired-banner'),
    expiredText: document.getElementById('pop-expired-text'),
    connectBtn: document.getElementById('pop-connect-btn'),
    connectText: document.getElementById('pop-connect-text'),
    loginLabel: document.getElementById('pop-login-label'),
    statusDot: document.getElementById('pop-status-dot'),
    statusText: document.getElementById('pop-status-text'),
    toast: document.getElementById('macos-toast'),
    toastTitle: document.getElementById('toast-title'),
    toastMessage: document.getElementById('toast-message'),
    ctxMenu: document.getElementById('macos-context-menu')
  };

  const tierColorFor = (pct) => {
    if (pct < 70) return 'var(--tier-ok)';
    if (pct < 90) return 'var(--tier-warn)';
    return 'var(--tier-critical)';
  };

  const showToast = (title, message) => {
    if (!el.toast || !el.toastTitle || !el.toastMessage) return;
    el.toastTitle.textContent = title;
    el.toastMessage.textContent = message;
    el.toast.hidden = false;
    clearTimeout(simState.toastTimer);
    simState.toastTimer = window.setTimeout(() => {
      el.toast.hidden = true;
    }, 3600);
  };

  const buildMiniChartPaths = (currentSession) => {
    const basePoints = [14, 22, 18, 35, 29, 48, 38, currentSession];
    const width = 232;
    const topY = 12;
    const bottomY = 76;
    const coords = basePoints.map((val, i) => {
      const x = (i / (basePoints.length - 1)) * width;
      const clamped = Math.max(0, Math.min(100, val));
      const y = bottomY - (clamped / 100) * (bottomY - topY);
      return { x: Number(x.toFixed(1)), y: Number(y.toFixed(1)) };
    });

    let linePath = `M ${coords[0].x} ${coords[0].y}`;
    for (let i = 0; i < coords.length - 1; i += 1) {
      const curr = coords[i];
      const next = coords[i + 1];
      const midX = ((curr.x + next.x) / 2).toFixed(1);
      linePath += ` C ${midX} ${curr.y}, ${midX} ${next.y}, ${next.x} ${next.y}`;
    }
    const last = coords[coords.length - 1];
    const areaPath = `${linePath} L ${last.x} ${bottomY} L 0 ${bottomY} Z`;
    return { linePath, areaPath, last };
  };

  const renderSimulator = () => {
    const t = I18N[simState.lang];
    const sPct = simState.session;
    const wPct = simState.weekly;
    const sColor = tierColorFor(sPct);
    const wColor = tierColorFor(wPct);

    if (el.heroInlineArc && el.heroInlinePct) {
      const circumference = 150.8;
      el.heroInlineArc.style.strokeDashoffset = String(circumference * (1 - sPct / 100));
      el.heroInlineArc.style.stroke = sColor;
      el.heroInlinePct.textContent = `${sPct}%`;
    }

    if (el.menubarPct) el.menubarPct.textContent = `${sPct}%`;
    if (el.slider) el.slider.value = String(sPct);
    if (el.sliderOut) el.sliderOut.textContent = `${sPct}%`;

    if (el.updatedLabel) el.updatedLabel.textContent = t.updated;
    if (el.sessionLabel) el.sessionLabel.textContent = t.session;
    if (el.sessionPct) el.sessionPct.textContent = `${sPct}%`;
    if (el.sessionBarWrap) el.sessionBarWrap.setAttribute('aria-valuenow', String(sPct));
    if (el.sessionFill) {
      el.sessionFill.style.width = `${sPct}%`;
      el.sessionFill.style.backgroundColor = sColor;
    }
    if (el.sessionReset) el.sessionReset.textContent = t.resetsIn(simState.sessionReset);

    if (el.sessionEta) {
      const computedEta =
        simState.eta ||
        (sPct >= 70 && sPct < 100
          ? `${Math.max(12, Math.round((100 - sPct) * 2.8))}min`
          : null);
      if (computedEta) {
        el.sessionEta.hidden = false;
        el.sessionEta.textContent = t.eta(computedEta);
      } else {
        el.sessionEta.hidden = true;
      }
    }

    if (el.weeklyLabel) el.weeklyLabel.textContent = t.weekly;
    if (el.weeklyPct) el.weeklyPct.textContent = `${wPct}%`;
    if (el.weeklyBarWrap) el.weeklyBarWrap.setAttribute('aria-valuenow', String(wPct));
    if (el.weeklyFill) {
      el.weeklyFill.style.width = `${wPct}%`;
      el.weeklyFill.style.backgroundColor = wColor;
    }
    if (el.weeklyReset) el.weeklyReset.textContent = t.resetsIn(simState.weeklyReset);

    const chart = buildMiniChartPaths(sPct);
    if (el.chartLine) el.chartLine.setAttribute('d', chart.linePath);
    if (el.chartArea) el.chartArea.setAttribute('d', chart.areaPath);
    if (el.chartDot) {
      el.chartDot.setAttribute('cx', String(chart.last.x));
      el.chartDot.setAttribute('cy', String(chart.last.y));
    }

    if (el.expiredBanner) el.expiredBanner.hidden = !simState.expired;
    if (el.expiredText) el.expiredText.textContent = t.expiredBanner;
    if (el.connectBtn) el.connectBtn.classList.toggle('is-expired', simState.expired);
    if (el.connectText) el.connectText.textContent = t.connect;
    if (el.loginLabel) el.loginLabel.textContent = t.loginToggle;

    if (el.statusDot && el.statusText) {
      el.statusDot.style.backgroundColor = simState.expired ? 'var(--tier-critical)' : 'var(--tier-ok)';
      el.statusText.textContent = simState.expired ? t.expiredStatus : t.connected;
    }

    const openLabel = document.querySelector('[data-ctx-label="open"]');
    const refreshLabel = document.querySelector('[data-ctx-label="refresh"]');
    const connectLabel = document.querySelector('[data-ctx-label="connect"]');
    const settingsLabel = document.querySelector('[data-ctx-label="settings"]');
    const quitLabel = document.querySelector('[data-ctx-label="quit"]');
    if (openLabel) openLabel.textContent = simState.popoverOpen ? t.ctxHide : t.ctxOpen;
    if (refreshLabel) refreshLabel.textContent = t.ctxRefresh;
    if (connectLabel) connectLabel.textContent = t.ctxConnect;
    if (settingsLabel) settingsLabel.textContent = t.ctxSettings;
    if (quitLabel) quitLabel.textContent = t.ctxQuit;

    const nowAxis = document.querySelector('#sim-mini-chart text:last-of-type');
    if (nowAxis) nowAxis.textContent = t.nowAxis;
  };

  const checkThresholdNotifications = (nextVal) => {
    const prev = simState.prevSession;
    const t = I18N[simState.lang];
    if (prev < 80 && nextVal >= 80 && nextVal < 95) {
      showToast(t.toast80Title, t.toast80Msg);
    } else if (prev < 95 && nextVal >= 95) {
      showToast(t.toast95Title, t.toast95Msg);
    } else if (prev >= 60 && nextVal <= 20) {
      showToast(t.toastResetTitle, t.toastResetMsg);
    }
    simState.prevSession = nextVal;
  };

  document.querySelectorAll('input[name="sim-scenario"]').forEach((radio) => {
    radio.addEventListener('change', (e) => {
      const preset = SCENARIOS[e.target.value];
      if (!preset) return;
      simState.session = preset.session;
      simState.weekly = preset.weekly;
      simState.sessionReset = preset.sessionReset;
      simState.weeklyReset = preset.weeklyReset;
      simState.eta = preset.eta;
      simState.expired = preset.expired;
      checkThresholdNotifications(preset.session);
      renderSimulator();
    });
  });

  if (el.slider) {
    el.slider.addEventListener('input', (e) => {
      const val = Number(e.target.value);
      simState.session = val;
      simState.weekly = Math.min(99, Math.max(20, Math.round(32 + val * 0.58)));
      simState.eta = null;
      simState.expired = false;
      checkThresholdNotifications(val);
      renderSimulator();
    });
  }

  document.querySelectorAll('input[name="sim-lang"]').forEach((radio) => {
    radio.addEventListener('change', (e) => {
      simState.lang = e.target.value;
      if (document.startViewTransition && !prefersReducedMotion()) {
        document.startViewTransition(() => renderSimulator());
      } else {
        renderSimulator();
      }
    });
  });

  if (el.togglePct && el.menubarPct) {
    el.togglePct.addEventListener('change', () => {
      el.menubarPct.hidden = !el.togglePct.checked;
    });
  }

  const togglePopover = (forceState) => {
    simState.popoverOpen = typeof forceState === 'boolean' ? forceState : !simState.popoverOpen;
    if (el.simPopover) el.simPopover.classList.toggle('is-closed', !simState.popoverOpen);
    if (el.menubarTrigger) el.menubarTrigger.setAttribute('aria-expanded', String(simState.popoverOpen));
    renderSimulator();
  };

  if (el.menubarTrigger) {
    el.menubarTrigger.addEventListener('click', () => {
      if (el.ctxMenu) el.ctxMenu.hidden = true;
      togglePopover();
    });
    el.menubarTrigger.addEventListener('contextmenu', (e) => {
      e.preventDefault();
      if (el.ctxMenu) el.ctxMenu.hidden = !el.ctxMenu.hidden;
    });
  }

  document.addEventListener('click', (e) => {
    if (
      el.ctxMenu &&
      !el.ctxMenu.hidden &&
      !el.ctxMenu.contains(e.target) &&
      !el.menubarTrigger?.contains(e.target)
    ) {
      el.ctxMenu.hidden = true;
    }
  });

  const triggerManualRefresh = () => {
    if (el.refreshBtn) {
      el.refreshBtn.classList.remove('is-spinning');
      void el.refreshBtn.offsetWidth;
      el.refreshBtn.classList.add('is-spinning');
    }
    const now = new Date();
    const hh = String(now.getHours()).padStart(2, '0');
    const mm = String(now.getMinutes()).padStart(2, '0');
    if (el.updatedTime) el.updatedTime.textContent = `${hh}:${mm}`;
  };

  if (el.refreshBtn) {
    el.refreshBtn.addEventListener('click', triggerManualRefresh);
  }

  document.querySelectorAll('[data-ctx]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const action = btn.dataset.ctx;
      if (el.ctxMenu) el.ctxMenu.hidden = true;
      if (action === 'toggle') togglePopover();
      if (action === 'refresh') {
        togglePopover(true);
        triggerManualRefresh();
      }
      if (action === 'connect' || action === 'settings') {
        const dlg = document.getElementById('download-dialog');
        if (dlg && typeof dlg.showModal === 'function') dlg.showModal();
      }
      if (action === 'quit') togglePopover(false);
    });
  });

  renderSimulator();

  /* --------------------------------------------------------------------------
     5. Scrollytelling Synchronization (Sticky Dial + Linear Projection)
     -------------------------------------------------------------------------- */
  const STORY_STATES = [
    {
      pct: 34,
      caption: 'Sessão sob controle',
      regLabel: 'Projeção ativa somente quando a inclinação atinge 100% antes do reinício.',
      showProj: false,
      bars: [true, false, false]
    },
    {
      pct: 68,
      caption: 'Ritmo acelerado detectado',
      regLabel: 'No ritmo atual, atinge o limite em ~1h 12min.',
      showProj: true,
      bars: [true, true, false]
    },
    {
      pct: 92,
      caption: 'Alerta nativo disparado aos 80% e 95%',
      regLabel: 'Restam poucos minutos antes de atingir o limite da janela atual.',
      showProj: true,
      bars: [true, true, true]
    },
    {
      pct: 0,
      caption: 'Janela renovada para 100% disponível',
      regLabel: 'A sessão foi reiniciada. Seu limite está disponível novamente.',
      showProj: false,
      bars: [false, false, false]
    }
  ];

  const storySteps = document.querySelectorAll('.story-step');
  const storyDialArc = document.getElementById('story-dial-arc');
  const storyDialPct = document.getElementById('story-dial-pct');
  const storyDialCaption = document.getElementById('story-dial-caption');
  const storyRegLabel = document.getElementById('story-reg-label');
  const storyRegProj = document.getElementById('story-reg-proj');
  const storyRegHit = document.getElementById('story-reg-hit');
  const storyBars = [
    document.getElementById('story-bar-1'),
    document.getElementById('story-bar-2'),
    document.getElementById('story-bar-3')
  ];

  const setStoryStep = (idx) => {
    const state = STORY_STATES[idx] || STORY_STATES[0];
    storySteps.forEach((step, i) => step.classList.toggle('is-active', i === idx));
    if (storyDialArc) {
      const len = 791.7;
      storyDialArc.style.strokeDashoffset = String(len * (1 - state.pct / 100));
    }
    if (storyDialPct) storyDialPct.textContent = `${state.pct}%`;
    if (storyDialCaption) storyDialCaption.textContent = state.caption;
    if (storyRegLabel) storyRegLabel.textContent = state.regLabel;
    if (storyRegProj) storyRegProj.style.opacity = state.showProj ? '1' : '0.18';
    if (storyRegHit) storyRegHit.style.opacity = state.showProj ? '1' : '0.18';
    storyBars.forEach((bar, i) => {
      if (bar) bar.classList.toggle('is-lit', state.bars[i]);
    });
  };

  if (storySteps.length) {
    const storyObserver = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            const idx = Number(entry.target.dataset.step || 0);
            setStoryStep(idx);
          }
        });
      },
      { rootMargin: '-32% 0px -42% 0px', threshold: 0.1 }
    );
    storySteps.forEach((step) => storyObserver.observe(step));
  }

  /* --------------------------------------------------------------------------
     6. Architecture Tabs (CSS Anchor Positioning + Fallback + View Transitions)
     -------------------------------------------------------------------------- */
  const tabList = document.querySelector('.arch-tablist');
  const tabs = Array.from(document.querySelectorAll('.arch-tab'));
  const panels = Array.from(document.querySelectorAll('.arch-panel'));

  const positionTabFallback = (activeTab) => {
    if (!tabList || !activeTab) return;
    tabList.style.setProperty('--tab-left', `${activeTab.offsetLeft}px`);
    tabList.style.setProperty('--tab-width', `${activeTab.offsetWidth}px`);
  };

  const activateTab = (tab) => {
    const targetId = tab.getAttribute('aria-controls');
    const updateDom = () => {
      tabs.forEach((t) => {
        const selected = t === tab;
        t.classList.toggle('is-active', selected);
        t.setAttribute('aria-selected', String(selected));
        t.tabIndex = selected ? 0 : -1;
      });
      panels.forEach((p) => {
        p.hidden = p.id !== targetId;
      });
      positionTabFallback(tab);
    };

    if (document.startViewTransition && !prefersReducedMotion()) {
      document.startViewTransition(updateDom);
    } else {
      updateDom();
    }
  };

  tabs.forEach((tab, idx) => {
    tab.addEventListener('click', () => activateTab(tab));
    tab.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
        e.preventDefault();
        const dir = e.key === 'ArrowRight' ? 1 : -1;
        const next = tabs[(idx + dir + tabs.length) % tabs.length];
        next.focus();
        activateTab(next);
      }
    });
  });

  if (tabs[0]) positionTabFallback(tabs[0]);
  window.addEventListener('resize', () => {
    const current = tabs.find((t) => t.classList.contains('is-active'));
    if (current) positionTabFallback(current);
  }, { passive: true });

  /* SwiftData 24h Inspector Points */
  const inspectorTime = document.getElementById('inspector-time');
  const inspectorVal = document.getElementById('inspector-val');
  const inspectorPts = document.querySelectorAll('.inspector-pt');

  inspectorPts.forEach((pt) => {
    const selectPt = () => {
      inspectorPts.forEach((p) => p.classList.remove('is-selected'));
      pt.classList.add('is-selected');
      if (inspectorTime) inspectorTime.textContent = pt.dataset.time || '';
      if (inspectorVal) inspectorVal.textContent = `${pt.dataset.val || '0%'} de sessão`;
    };
    pt.addEventListener('mouseenter', selectPt);
    pt.addEventListener('focus', selectPt);
  });

  /* Live Hotkey Recorder Demo */
  const hotkeyDisplay = document.getElementById('hotkey-display');
  const hotkeyKeys = document.getElementById('hotkey-keys');
  const hotkeyHint = document.getElementById('hotkey-hint');
  const modCtrl = document.getElementById('mod-ctrl');
  const modOpt = document.getElementById('mod-opt');
  const modCmd = document.getElementById('mod-cmd');
  const hotkeyReset = document.getElementById('hotkey-reset-btn');
  let currentKeyChar = 'U';
  let isRecordingKey = false;

  const renderHotkeyText = () => {
    const prefix = `${modCtrl?.checked ? '⌃' : ''}${modOpt?.checked ? '⌥' : ''}${modCmd?.checked ? '⌘' : ''}`;
    if (hotkeyKeys) hotkeyKeys.textContent = `${prefix || '⌘'}${currentKeyChar}`;
  };

  if (hotkeyDisplay) {
    hotkeyDisplay.addEventListener('click', () => {
      isRecordingKey = !isRecordingKey;
      hotkeyDisplay.classList.toggle('is-recording', isRecordingKey);
      if (hotkeyHint) {
        hotkeyHint.textContent = isRecordingKey
          ? 'Pressione qualquer letra ou número agora (Esc cancela)'
          : 'Clique aqui e pressione uma combinação com ⌃, ⌥ ou ⌘';
      }
    });

    hotkeyDisplay.addEventListener('keydown', (e) => {
      if (!isRecordingKey) return;
      if (e.key === 'Escape') {
        isRecordingKey = false;
        hotkeyDisplay.classList.remove('is-recording');
        if (hotkeyHint) hotkeyHint.textContent = 'Gravação cancelada. Clique para tentar novamente.';
        return;
      }
      if (/^[a-zA-Z0-9]$/.test(e.key)) {
        e.preventDefault();
        currentKeyChar = e.key.toUpperCase();
        if (e.ctrlKey && modCtrl) modCtrl.checked = true;
        if (e.altKey && modOpt) modOpt.checked = true;
        if (e.metaKey && modCmd) modCmd.checked = true;
        renderHotkeyText();
        isRecordingKey = false;
        hotkeyDisplay.classList.remove('is-recording');
        if (hotkeyHint) hotkeyHint.textContent = 'Atalho atualizado com sucesso.';
      }
    });
  }

  [modCtrl, modOpt, modCmd].forEach((cb) => {
    if (cb) cb.addEventListener('change', renderHotkeyText);
  });

  if (hotkeyReset) {
    hotkeyReset.addEventListener('click', () => {
      if (modCtrl) modCtrl.checked = true;
      if (modOpt) modOpt.checked = true;
      if (modCmd) modCmd.checked = true;
      currentKeyChar = 'U';
      renderHotkeyText();
    });
  }

  /* --------------------------------------------------------------------------
     7. Editorial Grid Specular Pointer Spotlight
     -------------------------------------------------------------------------- */
  const spotlightGrid = document.getElementById('spotlight-grid');
  if (spotlightGrid) {
    spotlightGrid.addEventListener('pointermove', (e) => {
      const rect = spotlightGrid.getBoundingClientRect();
      spotlightGrid.style.setProperty('--spot-x', `${e.clientX - rect.left}px`);
      spotlightGrid.style.setProperty('--spot-y', `${e.clientY - rect.top}px`);
    });
  }

  /* --------------------------------------------------------------------------
     8. Progressive Fallback for Invoker Commands & Light-Dismiss Dialog + Copy
     -------------------------------------------------------------------------- */
  const downloadDialog = document.getElementById('download-dialog');
  if (downloadDialog) {
    const supportsCommands = 'commandForElement' in HTMLButtonElement.prototype;
    if (!supportsCommands) {
      document.querySelectorAll('[commandfor="download-dialog"]').forEach((btn) => {
        btn.addEventListener('click', () => {
          if (btn.getAttribute('command') === 'show-modal') {
            downloadDialog.showModal();
          } else {
            downloadDialog.close();
          }
        });
      });
    }

    if (!('closedBy' in HTMLDialogElement.prototype)) {
      downloadDialog.addEventListener('click', (e) => {
        if (e.target === downloadDialog) downloadDialog.close();
      });
    }
  }

  const copyFeedback = document.getElementById('copy-feedback');
  const footerCopyStatus = document.getElementById('footer-copy-status');
  const installMethodRadios = document.querySelectorAll('input[name="install-method"]');
  const installPanels = document.querySelectorAll('[data-install-panel]');

  const switchInstallMethod = (method) => {
    installPanels.forEach((panel) => {
      panel.hidden = panel.dataset.installPanel !== method;
    });
    if (copyFeedback) copyFeedback.textContent = '';
  };

  const initialMethod = document.querySelector('input[name="install-method"]:checked')?.value || 'homebrew';
  switchInstallMethod(initialMethod);

  installMethodRadios.forEach((radio) => {
    radio.addEventListener('change', (e) => {
      switchInstallMethod(e.target.value);
    });
  });

  document.querySelectorAll('[data-open-install]').forEach((trigger) => {
    trigger.addEventListener('click', () => {
      const method = trigger.dataset.openInstall;
      const targetRadio = document.querySelector(`input[name="install-method"][value="${method}"]`);
      if (targetRadio) {
        targetRadio.checked = true;
        switchInstallMethod(method);
      }
      if (downloadDialog && typeof downloadDialog.showModal === 'function') {
        downloadDialog.showModal();
      }
    });
  });

  document.querySelectorAll('[data-copy-target]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const targetId = btn.dataset.copyTarget;
      const codeEl = targetId ? document.getElementById(targetId) : null;
      if (!codeEl) return;
      const isFooterBtn = targetId === 'footer-brew-cmd';
      const statusEl = isFooterBtn ? footerCopyStatus : copyFeedback;
      try {
        await navigator.clipboard.writeText(codeEl.textContent || '');
        if (btn.dataset.copyLabel) {
          btn.textContent = 'Copiado';
          btn.classList.add('is-copied');
          window.setTimeout(() => {
            btn.textContent = btn.dataset.copyLabel;
            btn.classList.remove('is-copied');
          }, 2000);
        }
        if (statusEl) statusEl.textContent = 'Comando copiado para a área de transferência.';
      } catch (_) {
        if (statusEl) statusEl.textContent = 'Selecione o comando acima e pressione ⌘C.';
      }
    });
  });

  const siteFooter = document.getElementById('site-footer');
  const footerWordmark = siteFooter?.querySelector('.footer-wordmark');
  if (siteFooter && footerWordmark) {
    siteFooter.addEventListener('pointermove', (e) => {
      if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
      const rect = footerWordmark.getBoundingClientRect();
      footerWordmark.style.setProperty('--fspot-x', `${e.clientX - rect.left}px`);
      footerWordmark.style.setProperty('--fspot-y', `${e.clientY - rect.top}px`);
    });
  }

  /* --------------------------------------------------------------------------
     9. Frame-Rate Independent Inertial Smooth Scroll & Anchor Navigation
     -------------------------------------------------------------------------- */
  const reducedMotionQuery = window.matchMedia('(prefers-reduced-motion: reduce)');
  const coarsePointerQuery = window.matchMedia('(pointer: coarse)');
  const finePointerQuery = window.matchMedia('(any-pointer: fine)');

  const isSmoothScrollEnabled = () =>
    !reducedMotionQuery.matches &&
    !(coarsePointerQuery.matches && !finePointerQuery.matches);

  const syncSmoothScrollClass = () => {
    document.documentElement.classList.toggle('has-smooth-scroll', isSmoothScrollEnabled());
  };
  syncSmoothScrollClass();
  reducedMotionQuery.addEventListener('change', syncSmoothScrollClass);

  const maxScrollY = () =>
    Math.max(0, document.documentElement.scrollHeight - window.innerHeight);

  const clampScrollY = (y) => Math.max(0, Math.min(maxScrollY(), y));

  let currentScrollY = window.scrollY;
  let targetScrollY = window.scrollY;
  let lastWrittenScrollY = window.scrollY;
  let scrollRafId = 0;
  let lastFrameTime = 0;
  let activeAnchorTween = null;

  const stopSmoothLoop = () => {
    if (scrollRafId) {
      cancelAnimationFrame(scrollRafId);
      scrollRafId = 0;
    }
    lastFrameTime = 0;
  };

  const applyInstantScroll = (y) => {
    lastWrittenScrollY = y;
    window.scrollTo({ top: y, behavior: 'instant' });
  };

  const easeOutQuint = (t) => 1 - Math.pow(1 - t, 5);

  const scrollStep = (now) => {
    if (!isSmoothScrollEnabled()) {
      stopSmoothLoop();
      return;
    }

    if (!lastFrameTime) lastFrameTime = now;
    const dt = Math.min((now - lastFrameTime) / 1000, 0.05);
    lastFrameTime = now;

    if (activeAnchorTween) {
      const elapsed = now - activeAnchorTween.startTime;
      const progress = Math.min(1, elapsed / activeAnchorTween.duration);
      const eased = easeOutQuint(progress);
      currentScrollY =
        activeAnchorTween.startY +
        (activeAnchorTween.endY - activeAnchorTween.startY) * eased;
      targetScrollY = currentScrollY;
      applyInstantScroll(currentScrollY);

      if (progress >= 1) {
        const done = activeAnchorTween.onDone;
        activeAnchorTween = null;
        stopSmoothLoop();
        if (done) done();
        return;
      }
      scrollRafId = requestAnimationFrame(scrollStep);
      return;
    }

    const diff = targetScrollY - currentScrollY;
    if (Math.abs(diff) < 0.35) {
      currentScrollY = targetScrollY;
      applyInstantScroll(currentScrollY);
      stopSmoothLoop();
      return;
    }

    const decay = 1 - Math.exp(-12.5 * dt);
    currentScrollY += diff * decay;
    applyInstantScroll(currentScrollY);
    scrollRafId = requestAnimationFrame(scrollStep);
  };

  const ensureSmoothLoop = () => {
    if (!scrollRafId) {
      lastFrameTime = 0;
      scrollRafId = requestAnimationFrame(scrollStep);
    }
  };

  const smoothScrollTo = (destY, onDone) => {
    const clamped = clampScrollY(destY);
    if (!isSmoothScrollEnabled()) {
      window.scrollTo({ top: clamped, behavior: 'auto' });
      if (onDone) onDone();
      return;
    }
    const startY = window.scrollY;
    currentScrollY = startY;
    targetScrollY = clamped;
    const distance = Math.abs(clamped - startY);
    if (distance < 1) {
      if (onDone) onDone();
      return;
    }
    activeAnchorTween = {
      startY,
      endY: clamped,
      startTime: performance.now(),
      duration: Math.min(920, Math.max(420, distance * 0.42)),
      onDone
    };
    ensureSmoothLoop();
  };

  const hasScrollableAncestor = (node, deltaY) => {
    let elNode = node instanceof Element ? node : null;
    while (elNode && elNode !== document.documentElement) {
      const style = window.getComputedStyle(elNode);
      const overflowY = style.overflowY;
      if ((overflowY === 'auto' || overflowY === 'scroll') && elNode.scrollHeight > elNode.clientHeight + 1) {
        const atTop = elNode.scrollTop <= 0;
        const atBottom = elNode.scrollTop + elNode.clientHeight >= elNode.scrollHeight - 1;
        if ((deltaY < 0 && !atTop) || (deltaY > 0 && !atBottom)) {
          return true;
        }
      }
      elNode = elNode.parentElement;
    }
    return false;
  };

  window.addEventListener(
    'wheel',
    (e) => {
      if (!isSmoothScrollEnabled()) return;
      if (e.ctrlKey || e.metaKey || downloadDialog?.open) return;
      if (Math.abs(e.deltaY) < Math.abs(e.deltaX) && Math.abs(e.deltaX) > 0) return;
      if (hasScrollableAncestor(e.target, e.deltaY)) return;

      let deltaPx = e.deltaY;
      if (e.deltaMode === 1) deltaPx *= 24;
      else if (e.deltaMode === 2) deltaPx *= window.innerHeight * 0.85;

      if (!deltaPx) return;
      e.preventDefault();

      if (activeAnchorTween) {
        activeAnchorTween = null;
        currentScrollY = window.scrollY;
        targetScrollY = currentScrollY;
      } else if (!scrollRafId) {
        currentScrollY = window.scrollY;
        targetScrollY = currentScrollY;
      }

      targetScrollY = clampScrollY(targetScrollY + deltaPx);
      ensureSmoothLoop();
    },
    { passive: false }
  );

  window.addEventListener(
    'scroll',
    () => {
      if (Math.abs(window.scrollY - lastWrittenScrollY) > 4) {
        activeAnchorTween = null;
        currentScrollY = window.scrollY;
        targetScrollY = window.scrollY;
        lastWrittenScrollY = window.scrollY;
        stopSmoothLoop();
      }
    },
    { passive: true }
  );

  const syncBounds = () => {
    targetScrollY = clampScrollY(targetScrollY);
    currentScrollY = clampScrollY(currentScrollY);
  };
  window.addEventListener('resize', syncBounds, { passive: true });
  if ('ResizeObserver' in window) {
    new ResizeObserver(syncBounds).observe(document.body);
  }

  document.querySelectorAll('a[href^="#"]').forEach((link) => {
    link.addEventListener('click', (e) => {
      const href = link.getAttribute('href');
      if (!href) return;
      const targetEl = href === '#' ? document.documentElement : document.querySelector(href);
      if (!targetEl) return;

      e.preventDefault();
      const headerOffset = href === '#top' || href === '#' ? 0 : (siteHeader?.offsetHeight || 68) + 12;
      const destY =
        href === '#top' || href === '#'
          ? 0
          : targetEl.getBoundingClientRect().top + window.scrollY - headerOffset;

      if (window.location.hash !== href) {
        history.pushState(null, '', href);
      }

      smoothScrollTo(destY, () => {
        if (href !== '#top' && href !== '#') {
          const hadTabIndex = targetEl.hasAttribute('tabindex');
          if (!hadTabIndex) targetEl.setAttribute('tabindex', '-1');
          targetEl.focus({ preventScroll: true });
          if (!hadTabIndex) {
            targetEl.addEventListener('blur', () => targetEl.removeAttribute('tabindex'), { once: true });
          }
        }
      });
    });
  });

  window.addEventListener('keydown', (e) => {
    if (!isSmoothScrollEnabled() || downloadDialog?.open) return;
    if (e.ctrlKey || e.metaKey || e.altKey) return;
    const active = document.activeElement;
    if (
      active &&
      active.matches('input, textarea, select, button, summary, [role="tab"], [role="button"], [contenteditable="true"]')
    ) {
      return;
    }

    const keySteps = {
      ArrowDown: 96,
      ArrowUp: -96,
      PageDown: window.innerHeight * 0.84,
      PageUp: -window.innerHeight * 0.84,
      ' ': (e.shiftKey ? -1 : 1) * window.innerHeight * 0.84
    };

    let nextTarget = null;
    if (e.key in keySteps) {
      nextTarget = clampScrollY((scrollRafId ? targetScrollY : window.scrollY) + keySteps[e.key]);
    } else if (e.key === 'Home') {
      nextTarget = 0;
    } else if (e.key === 'End') {
      nextTarget = maxScrollY();
    }

    if (nextTarget === null) return;
    e.preventDefault();
    if (!scrollRafId) currentScrollY = window.scrollY;
    activeAnchorTween = null;
    targetScrollY = nextTarget;
    ensureSmoothLoop();
  });

  /* --------------------------------------------------------------------------
     10. 3D Tilt & Specular Glare (vanilla-tilt.js + offline fallback)
     -------------------------------------------------------------------------- */
  const attachFallbackTilt = (element, opts) => {
    const max = opts.max ?? 6;
    const perspective = opts.perspective ?? 1100;
    const scale = opts.scale ?? 1.015;
    const speed = opts.speed ?? 450;
    const maxGlare = opts['max-glare'] ?? 0.14;
    let glareWrap = null;
    let glareInner = null;

    if (opts.glare) {
      glareWrap = document.createElement('div');
      glareWrap.className = 'js-tilt-glare';
      Object.assign(glareWrap.style, {
        position: 'absolute',
        inset: '0',
        overflow: 'hidden',
        pointerEvents: 'none'
      });
      glareInner = document.createElement('div');
      glareInner.className = 'js-tilt-glare-inner';
      Object.assign(glareInner.style, {
        position: 'absolute',
        top: '50%',
        left: '50%',
        width: '200%',
        height: '200%',
        background: 'linear-gradient(0deg, rgba(255,255,255,0) 0%, rgba(255,255,255,1) 100%)',
        transform: 'rotate(180deg) translate(-50%, -50%)',
        transformOrigin: '0% 0%',
        opacity: '0',
        pointerEvents: 'none',
        transition: `opacity ${speed}ms cubic-bezier(.03,.98,.52,.99)`
      });
      glareWrap.appendChild(glareInner);
      if (getComputedStyle(element).position === 'static') element.style.position = 'relative';
      element.appendChild(glareWrap);
    }

    const onEnter = () => {
      element.style.transition = `transform ${speed}ms cubic-bezier(.03,.98,.52,.99)`;
    };
    const onMove = (e) => {
      const rect = element.getBoundingClientRect();
      const px = Math.min(1, Math.max(0, (e.clientX - rect.left) / rect.width));
      const py = Math.min(1, Math.max(0, (e.clientY - rect.top) / rect.height));
      const tiltX = (max - px * max * 2).toFixed(2);
      const tiltY = (py * max * 2 - max).toFixed(2);
      element.style.transform = `perspective(${perspective}px) rotateX(${tiltY}deg) rotateY(${tiltX}deg) scale3d(${scale}, ${scale}, ${scale})`;
      if (glareInner) {
        const angle = Math.atan2(e.clientX - (rect.left + rect.width / 2), -(e.clientY - (rect.top + rect.height / 2))) * (180 / Math.PI);
        glareInner.style.transform = `rotate(${angle}deg) translate(-50%, -50%)`;
        glareInner.style.opacity = String(py * maxGlare);
      }
    };
    const onLeave = () => {
      element.style.transition = `transform ${speed}ms cubic-bezier(.03,.98,.52,.99)`;
      element.style.transform = `perspective(${perspective}px) rotateX(0deg) rotateY(0deg) scale3d(1, 1, 1)`;
      if (glareInner) glareInner.style.opacity = '0';
    };

    element.addEventListener('pointerenter', onEnter);
    element.addEventListener('pointermove', onMove);
    element.addEventListener('pointerleave', onLeave);
    element.vanillaTilt = {
      destroy() {
        element.removeEventListener('pointerenter', onEnter);
        element.removeEventListener('pointermove', onMove);
        element.removeEventListener('pointerleave', onLeave);
        element.style.transform = '';
        glareWrap?.remove();
        delete element.vanillaTilt;
      }
    };
  };

  const TILT_TARGETS = [
    {
      selector: '.usage-popover',
      options: { max: 6, speed: 450, perspective: 1100, scale: 1.015, glare: true, 'max-glare': 0.15, gyroscope: false }
    },
    {
      selector: '.telemetry-instrument',
      options: { max: 7, speed: 480, perspective: 1050, scale: 1.015, glare: true, 'max-glare': 0.14, gyroscope: false }
    },
    {
      selector: '.arch-demo',
      options: { max: 5, speed: 420, perspective: 1150, scale: 1.015, glare: true, 'max-glare': 0.1, gyroscope: false }
    }
  ];

  const syncTilt = () => {
    const canTilt =
      !reducedMotionQuery.matches &&
      !(coarsePointerQuery.matches && !finePointerQuery.matches);

    TILT_TARGETS.forEach(({ selector, options }) => {
      document.querySelectorAll(selector).forEach((elNode) => {
        if (!canTilt) {
          elNode.vanillaTilt?.destroy();
          return;
        }
        if (elNode.vanillaTilt) return;
        if (window.VanillaTilt) {
          window.VanillaTilt.init(elNode, options);
        } else {
          attachFallbackTilt(elNode, options);
        }
      });
    });
  };

  syncTilt();
  reducedMotionQuery.addEventListener('change', syncTilt);
})();
