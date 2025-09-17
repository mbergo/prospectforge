/**
 * Analytics and Error Tracking Module for ProspectForge
 * Integrates Sentry, Google Analytics, and custom metrics
 */

import * as Sentry from '@sentry/browser';
import { analytics } from '@vercel/analytics';

// Sentry configuration
export function initSentry() {
  if (window.location.hostname === 'pf.wfservices.dev') {
    Sentry.init({
      dsn: 'YOUR_SENTRY_DSN', // Replace with actual DSN
      environment: 'production',
      integrations: [
        new Sentry.BrowserTracing(),
        new Sentry.Replay({
          maskAllText: false,
          maskAllInputs: true,
          blockAllMedia: false,
          sampling: {
            session: 0.1, // 10% of sessions
            error: 1.0, // 100% of sessions with errors
          },
        }),
      ],
      tracesSampleRate: 0.1, // 10% of transactions
      release: 'prospectforge@1.0.0',
      beforeSend(event, hint) {
        // Filter out non-critical errors
        if (event.exception) {
          const error = hint.originalException;
          // Ignore network errors from third-party scripts
          if (error && error.message && error.message.includes('Script error')) {
            return null;
          }
        }
        return event;
      },
    });

    // Identify user if logged in
    const userId = localStorage.getItem('userId');
    if (userId) {
      Sentry.setUser({ id: userId });
    }
  }
}

// Google Analytics 4 configuration
export function initGoogleAnalytics() {
  const GA_MEASUREMENT_ID = 'G-XXXXXXXXXX'; // Replace with actual ID

  // Load gtag script
  const script = document.createElement('script');
  script.async = true;
  script.src = `https://www.googletagmanager.com/gtag/js?id=${GA_MEASUREMENT_ID}`;
  document.head.appendChild(script);

  // Initialize gtag
  window.dataLayer = window.dataLayer || [];
  window.gtag = function() {
    window.dataLayer.push(arguments);
  };

  gtag('js', new Date());
  gtag('config', GA_MEASUREMENT_ID, {
    send_page_view: true,
    cookie_flags: 'SameSite=None;Secure'
  });

  // Enhanced ecommerce tracking for conversions
  gtag('event', 'page_view', {
    page_title: document.title,
    page_location: window.location.href,
    page_path: window.location.pathname,
    send_to: GA_MEASUREMENT_ID
  });
}

// Custom event tracking
export function trackEvent(category, action, label, value) {
  // Google Analytics
  if (window.gtag) {
    gtag('event', action, {
      event_category: category,
      event_label: label,
      value: value
    });
  }

  // Vercel Analytics
  if (analytics) {
    analytics.track(action, {
      category,
      label,
      value
    });
  }

  // Custom backend tracking
  sendToBackend('event', {
    category,
    action,
    label,
    value,
    timestamp: Date.now(),
    page: window.location.pathname,
    referrer: document.referrer,
    userAgent: navigator.userAgent
  });
}

// Conversion tracking
export function trackConversion(type, value) {
  const conversions = {
    'student_signup': { value: 50, currency: 'USD' },
    'mentor_signup': { value: 100, currency: 'USD' },
    'form_submission': { value: 25, currency: 'USD' },
    'roi_calculator': { value: 10, currency: 'USD' }
  };

  const conversion = conversions[type] || { value: value || 0, currency: 'USD' };

  // Google Analytics conversion
  if (window.gtag) {
    gtag('event', 'conversion', {
      send_to: 'AW-XXXXXXXXX/XXXXX', // Replace with conversion ID
      value: conversion.value,
      currency: conversion.currency,
      transaction_id: generateTransactionId()
    });
  }

  // Track in Sentry
  Sentry.addBreadcrumb({
    category: 'conversion',
    message: `Conversion: ${type}`,
    level: 'info',
    data: conversion
  });

  trackEvent('Conversion', type, null, conversion.value);
}

// User behavior tracking
export function trackUserJourney(checkpoint) {
  const journey = JSON.parse(localStorage.getItem('userJourney') || '[]');
  journey.push({
    checkpoint,
    timestamp: Date.now(),
    page: window.location.pathname
  });
  localStorage.setItem('userJourney', JSON.stringify(journey));

  // Send milestone events
  const milestones = {
    'viewed_problems': 10,
    'started_application': 25,
    'completed_application': 100,
    'viewed_mission': 5,
    'used_calculator': 15
  };

  if (milestones[checkpoint]) {
    trackEvent('Journey', checkpoint, null, milestones[checkpoint]);
  }
}

// Scroll depth tracking
export function initScrollTracking() {
  let maxScroll = 0;
  const thresholds = [25, 50, 75, 90, 100];
  const tracked = new Set();

  function calculateScrollPercentage() {
    const windowHeight = window.innerHeight;
    const documentHeight = document.documentElement.scrollHeight;
    const scrollTop = window.pageYOffset || document.documentElement.scrollTop;
    return Math.round((scrollTop + windowHeight) / documentHeight * 100);
  }

  function handleScroll() {
    const scrollPercentage = calculateScrollPercentage();

    if (scrollPercentage > maxScroll) {
      maxScroll = scrollPercentage;

      thresholds.forEach(threshold => {
        if (scrollPercentage >= threshold && !tracked.has(threshold)) {
          tracked.add(threshold);
          trackEvent('Engagement', 'scroll_depth', `${threshold}%`, threshold);
        }
      });
    }
  }

  // Debounced scroll handler
  let scrollTimer;
  window.addEventListener('scroll', () => {
    clearTimeout(scrollTimer);
    scrollTimer = setTimeout(handleScroll, 100);
  });

  // Track on page unload
  window.addEventListener('beforeunload', () => {
    if (maxScroll > 0) {
      trackEvent('Engagement', 'max_scroll_depth', `${maxScroll}%`, maxScroll);
    }
  });
}

// Time on page tracking
export function initTimeTracking() {
  const startTime = Date.now();
  let isActive = true;
  let totalActiveTime = 0;
  let lastActiveTime = startTime;

  // Track active/inactive state
  const handleActivity = () => {
    if (!isActive) {
      isActive = true;
      lastActiveTime = Date.now();
    }
  };

  const handleInactivity = () => {
    if (isActive) {
      isActive = false;
      totalActiveTime += Date.now() - lastActiveTime;
    }
  };

  // Activity listeners
  ['mousedown', 'mousemove', 'keypress', 'scroll', 'touchstart'].forEach(event => {
    document.addEventListener(event, handleActivity, { passive: true });
  });

  // Inactivity after 30 seconds
  let inactivityTimer;
  const resetInactivityTimer = () => {
    clearTimeout(inactivityTimer);
    handleActivity();
    inactivityTimer = setTimeout(handleInactivity, 30000);
  };

  ['mousedown', 'mousemove', 'keypress', 'scroll', 'touchstart'].forEach(event => {
    document.addEventListener(event, resetInactivityTimer, { passive: true });
  });

  // Page visibility API
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) {
      handleInactivity();
    } else {
      handleActivity();
    }
  });

  // Send time metrics on unload
  window.addEventListener('beforeunload', () => {
    if (isActive) {
      totalActiveTime += Date.now() - lastActiveTime;
    }

    const totalTime = Date.now() - startTime;
    const metrics = {
      total_time: Math.round(totalTime / 1000),
      active_time: Math.round(totalActiveTime / 1000),
      engagement_rate: Math.round(totalActiveTime / totalTime * 100)
    };

    trackEvent('Engagement', 'time_on_page', window.location.pathname, metrics.total_time);
    trackEvent('Engagement', 'active_time', window.location.pathname, metrics.active_time);
    trackEvent('Engagement', 'engagement_rate', window.location.pathname, metrics.engagement_rate);
  });
}

// Error tracking
export function trackError(error, context = {}) {
  // Send to Sentry
  Sentry.captureException(error, {
    contexts: {
      custom: context
    }
  });

  // Custom error tracking
  sendToBackend('error', {
    message: error.message,
    stack: error.stack,
    context,
    timestamp: Date.now(),
    page: window.location.pathname,
    userAgent: navigator.userAgent
  });
}

// Backend communication
async function sendToBackend(type, data) {
  try {
    const response = await fetch('/api/analytics', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({
        type,
        data,
        session: getSessionId()
      })
    });

    if (!response.ok) {
      throw new Error(`Analytics request failed: ${response.status}`);
    }
  } catch (error) {
    // Store locally if offline
    const stored = JSON.parse(localStorage.getItem('analytics_queue') || '[]');
    stored.push({ type, data, timestamp: Date.now() });
    localStorage.setItem('analytics_queue', JSON.stringify(stored.slice(-50)));
  }
}

// Session management
function getSessionId() {
  let sessionId = sessionStorage.getItem('sessionId');
  if (!sessionId) {
    sessionId = generateTransactionId();
    sessionStorage.setItem('sessionId', sessionId);
  }
  return sessionId;
}

function generateTransactionId() {
  return `${Date.now()}-${Math.random().toString(36).substr(2, 9)}`;
}

// Send queued analytics when online
window.addEventListener('online', () => {
  const queue = JSON.parse(localStorage.getItem('analytics_queue') || '[]');
  if (queue.length > 0) {
    queue.forEach(item => {
      sendToBackend(item.type, item.data);
    });
    localStorage.removeItem('analytics_queue');
  }
});

// Initialize all tracking
export function initAnalytics() {
  initSentry();
  initGoogleAnalytics();
  initScrollTracking();
  initTimeTracking();

  // Track initial page view
  trackUserJourney('page_view');

  // Set up global error handler
  window.addEventListener('error', (event) => {
    trackError(event.error, {
      message: event.message,
      filename: event.filename,
      lineno: event.lineno,
      colno: event.colno
    });
  });

  // Track unhandled promise rejections
  window.addEventListener('unhandledrejection', (event) => {
    trackError(new Error(event.reason), {
      type: 'unhandledRejection',
      reason: event.reason
    });
  });

  console.log('📊 Analytics initialized');
}

// Export for global access
window.ProspectForgeAnalytics = {
  trackEvent,
  trackConversion,
  trackUserJourney,
  trackError
};