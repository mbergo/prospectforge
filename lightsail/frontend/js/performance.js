/**
 * Performance optimization module for ProspectForge
 * Handles lazy loading, prefetching, and Core Web Vitals monitoring
 */

import { onCLS, onFID, onFCP, onLCP, onTTFB, onINP } from 'web-vitals';
import lazySizes from 'lazysizes';
import quicklink from 'quicklink/dist/quicklink.mjs';

// Initialize lazy loading for images
lazySizes.cfg.lazyClass = 'lazy';
lazySizes.cfg.loadedClass = 'lazy-loaded';
lazySizes.cfg.loadingClass = 'lazy-loading';
lazySizes.cfg.preloadAfterLoad = true;
lazySizes.cfg.expand = 100;

// Web Vitals monitoring
const vitalsEndpoint = '/api/vitals';

function sendToAnalytics({ name, delta, value, id, rating }) {
  const body = {
    metric: name,
    value: Math.round(value),
    delta: Math.round(delta),
    id,
    rating,
    page: window.location.pathname,
    connection: navigator.connection?.effectiveType || 'unknown',
    device: /Mobile/.test(navigator.userAgent) ? 'mobile' : 'desktop',
    timestamp: Date.now()
  };

  // Use sendBeacon for reliability
  if (navigator.sendBeacon) {
    navigator.sendBeacon(vitalsEndpoint, JSON.stringify(body));
  } else {
    // Fallback to fetch
    fetch(vitalsEndpoint, {
      method: 'POST',
      body: JSON.stringify(body),
      headers: { 'Content-Type': 'application/json' },
      keepalive: true
    }).catch(() => {
      // Store locally if offline
      const stored = JSON.parse(localStorage.getItem('vitals') || '[]');
      stored.push(body);
      localStorage.setItem('vitals', JSON.stringify(stored.slice(-100))); // Keep last 100
    });
  }
}

// Monitor Core Web Vitals
export function initVitalsMonitoring() {
  onCLS(sendToAnalytics);
  onFID(sendToAnalytics);
  onFCP(sendToAnalytics);
  onLCP(sendToAnalytics);
  onTTFB(sendToAnalytics);
  onINP(sendToAnalytics);

  // Send stored vitals when back online
  window.addEventListener('online', () => {
    const stored = JSON.parse(localStorage.getItem('vitals') || '[]');
    if (stored.length > 0) {
      fetch(vitalsEndpoint, {
        method: 'POST',
        body: JSON.stringify(stored),
        headers: { 'Content-Type': 'application/json' }
      }).then(() => {
        localStorage.removeItem('vitals');
      });
    }
  });
}

// Prefetching strategy
export function initPrefetching() {
  // Wait for page load and idle
  window.addEventListener('load', () => {
    requestIdleCallback(() => {
      quicklink.listen({
        limit: 10,
        delay: 0,
        timeout: 3000,
        priority: true,
        origins: [location.hostname, 'pf.wfservices.dev'],
        ignores: [
          /\/api\//,
          /\.pdf$/,
          /\.zip$/,
          uri => uri.includes('#'),
          (uri, elem) => elem.hasAttribute('noprefetch')
        ]
      });
    });
  });
}

// Resource hints
export function addResourceHints() {
  const head = document.head;

  // DNS prefetch for external domains
  const dnsPrefetch = [
    'https://fonts.googleapis.com',
    'https://fonts.gstatic.com',
    'https://cdn.jsdelivr.net'
  ];

  dnsPrefetch.forEach(url => {
    const link = document.createElement('link');
    link.rel = 'dns-prefetch';
    link.href = url;
    head.appendChild(link);
  });

  // Preconnect to critical domains
  const preconnect = [
    { url: 'https://fonts.googleapis.com', crossorigin: true },
    { url: 'https://fonts.gstatic.com', crossorigin: true }
  ];

  preconnect.forEach(({ url, crossorigin }) => {
    const link = document.createElement('link');
    link.rel = 'preconnect';
    link.href = url;
    if (crossorigin) link.crossOrigin = 'anonymous';
    head.appendChild(link);
  });
}

// Intersection Observer for animations
export function initAnimationObserver() {
  const animatedElements = document.querySelectorAll('[data-animate]');

  if ('IntersectionObserver' in window) {
    const observer = new IntersectionObserver(
      (entries) => {
        entries.forEach(entry => {
          if (entry.isIntersecting) {
            const element = entry.target;
            const animation = element.dataset.animate;
            element.classList.add(`animate-${animation}`);
            observer.unobserve(element);
          }
        });
      },
      {
        threshold: 0.1,
        rootMargin: '50px'
      }
    );

    animatedElements.forEach(el => observer.observe(el));
  } else {
    // Fallback: show all elements immediately
    animatedElements.forEach(el => {
      const animation = el.dataset.animate;
      el.classList.add(`animate-${animation}`);
    });
  }
}

// Adaptive loading based on connection
export function getLoadingStrategy() {
  const connection = navigator.connection;

  if (!connection) {
    return 'standard';
  }

  const effectiveType = connection.effectiveType;
  const saveData = connection.saveData;

  if (saveData || effectiveType === 'slow-2g' || effectiveType === '2g') {
    return 'minimal';
  } else if (effectiveType === '3g') {
    return 'balanced';
  } else {
    return 'full';
  }
}

// Dynamic imports for non-critical features
export async function loadFeature(feature) {
  switch (feature) {
    case 'calculator':
      return import('./features/roi-calculator.js');
    case 'forms':
      return import('./features/form-handler.js');
    case 'modals':
      return import('./features/modal-system.js');
    case 'admin':
      return import('./features/admin-dashboard.js');
    default:
      throw new Error(`Unknown feature: ${feature}`);
  }
}

// Performance marks for custom metrics
export function markPerformance(name) {
  if (performance && performance.mark) {
    performance.mark(name);
  }
}

export function measurePerformance(name, startMark, endMark) {
  if (performance && performance.measure) {
    try {
      performance.measure(name, startMark, endMark);
      const measures = performance.getEntriesByName(name);
      if (measures.length > 0) {
        const duration = measures[measures.length - 1].duration;
        sendToAnalytics({
          name: `custom.${name}`,
          value: duration,
          delta: duration,
          id: generateUniqueId(),
          rating: duration < 1000 ? 'good' : duration < 3000 ? 'needs-improvement' : 'poor'
        });
      }
    } catch (e) {
      console.error('Performance measurement failed:', e);
    }
  }
}

function generateUniqueId() {
  return `${Date.now()}-${Math.random().toString(36).substr(2, 9)}`;
}

// Initialize everything
export function init() {
  // Add resource hints immediately
  addResourceHints();

  // Wait for DOM ready
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', () => {
      initVitalsMonitoring();
      initAnimationObserver();
    });
  } else {
    initVitalsMonitoring();
    initAnimationObserver();
  }

  // Wait for load event for prefetching
  window.addEventListener('load', () => {
    initPrefetching();
  });
}

// Auto-initialize if not imported as module
if (typeof window !== 'undefined' && !window.__PERF_INITIALIZED__) {
  window.__PERF_INITIALIZED__ = true;
  init();
}