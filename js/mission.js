/**
 * ProspectForge Mission Page JavaScript
 * Handles modal interactions and navigation for the mission page
 */

(function() {
    'use strict';

    // DOM Elements
    const joinWaitlistBtn = document.getElementById('join-waitlist-nav');
    const waitlistSelectionModal = document.getElementById('waitlist-selection-modal');
    const closeButtons = document.querySelectorAll('[data-modal]');
    const studentWaitlistBtn = document.getElementById('select-student');
    const mentorWaitlistBtn = document.getElementById('select-mentor');
    const navToggle = document.querySelector('.nav-toggle');
    const navMenu = document.querySelector('.nav-menu');

    // Initialize when DOM is loaded
    document.addEventListener('DOMContentLoaded', function() {
        initializeEventListeners();
        initializeAnimations();
    });

    /**
     * Initialize all event listeners
     */
    function initializeEventListeners() {
        // Join waitlist button
        if (joinWaitlistBtn) {
            joinWaitlistBtn.addEventListener('click', function(e) {
                e.preventDefault();
                openModal('waitlist-selection-modal');
            });
        }

        // Modal close buttons
        closeButtons.forEach(button => {
            button.addEventListener('click', function(e) {
                e.preventDefault();
                const modalId = this.getAttribute('data-modal');
                closeModal(modalId);
            });
        });

        // Waitlist selection buttons
        if (studentWaitlistBtn) {
            studentWaitlistBtn.addEventListener('click', function(e) {
                e.preventDefault();
                closeModal('waitlist-selection-modal');
                window.location.href = 'student-waitlist.html';
            });
        }

        if (mentorWaitlistBtn) {
            mentorWaitlistBtn.addEventListener('click', function(e) {
                e.preventDefault();
                closeModal('waitlist-selection-modal');
                window.location.href = 'mentor-waitlist.html';
            });
        }

        // Mobile navigation toggle
        if (navToggle && navMenu) {
            navToggle.addEventListener('click', function(e) {
                e.preventDefault();
                toggleMobileNav();
            });
        }

        // Close modal when clicking outside
        window.addEventListener('click', function(e) {
            if (e.target.classList.contains('modal')) {
                const modalId = e.target.id;
                closeModal(modalId);
            }
        });

        // Close modal with Escape key
        document.addEventListener('keydown', function(e) {
            if (e.key === 'Escape') {
                const openModal = document.querySelector('.modal.show');
                if (openModal) {
                    closeModal(openModal.id);
                }
            }
        });

        // Smooth scrolling for internal links
        const internalLinks = document.querySelectorAll('a[href^="#"]');
        internalLinks.forEach(link => {
            link.addEventListener('click', function(e) {
                e.preventDefault();
                const targetId = this.getAttribute('href');
                const targetElement = document.querySelector(targetId);
                
                if (targetElement) {
                    smoothScrollTo(targetElement);
                }
            });
        });
    }

    /**
     * Open modal by ID
     */
    function openModal(modalId) {
        const modal = document.getElementById(modalId);
        if (modal) {
            modal.classList.add('show');
            document.body.style.overflow = 'hidden';
            
            // Focus management for accessibility
            const firstFocusable = modal.querySelector('button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])');
            if (firstFocusable) {
                setTimeout(() => firstFocusable.focus(), 100);
            }
        }
    }

    /**
     * Close modal by ID
     */
    function closeModal(modalId) {
        const modal = document.getElementById(modalId);
        if (modal && modal.classList.contains('show')) {
            modal.classList.remove('show');
            document.body.style.overflow = '';
            
            // Return focus to trigger element if needed
            if (joinWaitlistBtn && modalId === 'waitlist-selection-modal') {
                joinWaitlistBtn.focus();
            }
        }
    }

    /**
     * Toggle mobile navigation
     */
    function toggleMobileNav() {
        navToggle.classList.toggle('active');
        navMenu.classList.toggle('active');
        
        // Update ARIA attribute for accessibility
        const isExpanded = navMenu.classList.contains('active');
        navToggle.setAttribute('aria-expanded', isExpanded);
    }

    /**
     * Smooth scroll to element with offset for fixed header
     */
    function smoothScrollTo(element) {
        const headerHeight = document.querySelector('.header').offsetHeight;
        const elementPosition = element.getBoundingClientRect().top + window.pageYOffset;
        const offsetPosition = elementPosition - headerHeight - 20;

        window.scrollTo({
            top: offsetPosition,
            behavior: 'smooth'
        });
    }

    /**
     * Initialize scroll-based animations
     */
    function initializeAnimations() {
        // Intersection Observer for fade-in animations
        const observerOptions = {
            threshold: 0.1,
            rootMargin: '0px 0px -50px 0px'
        };

        const observer = new IntersectionObserver((entries) => {
            entries.forEach(entry => {
                if (entry.isIntersecting) {
                    entry.target.classList.add('animate-in');
                }
            });
        }, observerOptions);

        // Observe elements that should animate in
        const animateElements = document.querySelectorAll('.objective-card, .philosophy-item, .vision-milestone, .timeline-item');
        animateElements.forEach(element => {
            element.classList.add('animate-on-scroll');
            observer.observe(element);
        });
    }

    /**
     * Handle scroll effects
     */
    function handleScrollEffects() {
        const scrollY = window.scrollY;
        const header = document.querySelector('.header');
        
        // Add shadow to header on scroll
        if (scrollY > 50) {
            header.classList.add('scrolled');
        } else {
            header.classList.remove('scrolled');
        }
    }

    // Initialize scroll effects
    window.addEventListener('scroll', handleScrollEffects);
    handleScrollEffects(); // Run once on load

    /**
     * Analytics tracking (placeholder for future implementation)
     */
    function trackEvent(eventName, eventData = {}) {
        console.log(`Event: ${eventName}`, eventData);
        
        // Future implementation could include:
        // - Google Analytics 4 events
        // - Facebook Pixel events
        // - Custom analytics endpoints
    }

    // Track page view
    trackEvent('mission_page_view', {
        page: 'mission',
        timestamp: new Date().toISOString()
    });

})();