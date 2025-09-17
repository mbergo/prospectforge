// ProspectForge Main JavaScript File
// Handles all interactive functionality including navigation, modals, forms, and ROI calculator

(function() {
    'use strict';

    // DOM Elements
    const navToggle = document.querySelector('.nav-toggle');
    const navMenu = document.querySelector('.nav-menu');
    const modals = document.querySelectorAll('.modal');
    const closeButtons = document.querySelectorAll('.close');
    
    // Page navigation buttons
    const studentTriggers = document.querySelectorAll('#join-student-hero, #join-student-waitlist, #student-waitlist-footer');
    const mentorTriggers = document.querySelectorAll('#become-mentor-hero, #become-mentor-cta, #mentor-signup-footer');

    // Initialize the application
    function init() {
        setupEventListeners();
        setupSmoothScrolling();
        setupHeaderScroll();
        setupModalTriggers();
        setupFormHandlers();
        setupROICalculator();
    }

    // Setup all event listeners
    function setupEventListeners() {
        // Mobile navigation toggle
        if (navToggle && navMenu) {
            navToggle.addEventListener('click', toggleMobileNav);
        }

        // Close modals when clicking outside
        modals.forEach(modal => {
            modal.addEventListener('click', function(e) {
                if (e.target === modal) {
                    closeModal(modal);
                }
            });
        });

        // Close buttons
        closeButtons.forEach(button => {
            button.addEventListener('click', function() {
                const modalId = this.getAttribute('data-modal');
                const modal = document.getElementById(modalId);
                if (modal) {
                    closeModal(modal);
                }
            });
        });

        // Escape key to close modals
        document.addEventListener('keydown', function(e) {
            if (e.key === 'Escape') {
                const openModal = document.querySelector('.modal[style*="block"]');
                if (openModal) {
                    closeModal(openModal);
                }
            }
        });
    }

    // Setup smooth scrolling for navigation links
    function setupSmoothScrolling() {
        const navLinks = document.querySelectorAll('.nav-menu a[href^="#"]');
        
        navLinks.forEach(link => {
            link.addEventListener('click', function(e) {
                e.preventDefault();
                const targetId = this.getAttribute('href');
                const targetSection = document.querySelector(targetId);
                
                if (targetSection) {
                    const headerHeight = document.querySelector('.header').offsetHeight;
                    const targetPosition = targetSection.offsetTop - headerHeight - 20;
                    
                    window.scrollTo({
                        top: targetPosition,
                        behavior: 'smooth'
                    });

                    // Close mobile menu if open
                    if (navMenu.classList.contains('active')) {
                        toggleMobileNav();
                    }
                }
            });
        });
    }

    // Setup header scroll effects
    function setupHeaderScroll() {
        const header = document.querySelector('.header');
        let lastScrollY = window.scrollY;

        window.addEventListener('scroll', function() {
            const currentScrollY = window.scrollY;
            
            if (currentScrollY > 100) {
                header.style.background = 'rgba(255, 255, 255, 0.98)';
                header.style.boxShadow = '0 2px 20px rgba(0, 0, 0, 0.1)';
            } else {
                header.style.background = 'rgba(255, 255, 255, 0.95)';
                header.style.boxShadow = 'none';
            }

            lastScrollY = currentScrollY;
        });
    }

    // Setup page navigation triggers
    function setupModalTriggers() {
        // Waitlist selection triggers (general join waitlist buttons)
        const waitlistTriggers = document.querySelectorAll('#join-waitlist-nav');
        waitlistTriggers.forEach(trigger => {
            trigger.addEventListener('click', function() {
                openModal('waitlist-selection-modal');
            });
        });

        // Student waitlist triggers (specific student buttons)
        studentTriggers.forEach(trigger => {
            trigger.addEventListener('click', function() {
                window.location.href = 'student-waitlist.html';
            });
        });

        // Mentor waitlist triggers (specific mentor buttons)
        mentorTriggers.forEach(trigger => {
            trigger.addEventListener('click', function() {
                window.location.href = 'mentor-waitlist.html';
            });
        });

        // Selection modal handlers
        const selectStudent = document.getElementById('select-student');
        const selectMentor = document.getElementById('select-mentor');
        
        if (selectStudent) {
            selectStudent.addEventListener('click', function() {
                window.location.href = 'student-waitlist.html';
            });
        }
        
        if (selectMentor) {
            selectMentor.addEventListener('click', function() {
                window.location.href = 'mentor-waitlist.html';
            });
        }
    }

    // Setup form handlers
    function setupFormHandlers() {
        // Student signup form
        const studentForm = document.getElementById('student-signup');
        if (studentForm) {
            studentForm.addEventListener('submit', handleStudentSignup);
        }

        // Mentor signup form
        const mentorForm = document.getElementById('mentor-signup');
        if (mentorForm) {
            mentorForm.addEventListener('submit', handleMentorSignup);
        }
    }

    // Setup ROI Calculator
    function setupROICalculator() {
        const roiForm = document.getElementById('roi-calculator');
        if (roiForm) {
            roiForm.addEventListener('submit', calculateROI);
        }
    }

    // Mobile navigation toggle
    function toggleMobileNav() {
        navMenu.classList.toggle('active');
        navToggle.classList.toggle('active');
    }

    // Modal functions
    function openModal(modalId) {
        const modal = document.getElementById(modalId);
        if (modal) {
            modal.style.display = 'block';
            document.body.style.overflow = 'hidden';
            
            // Focus first input if available
            const firstInput = modal.querySelector('input, select, textarea');
            if (firstInput) {
                setTimeout(() => firstInput.focus(), 100);
            }
        }
    }

    function closeModal(modal) {
        modal.style.display = 'none';
        document.body.style.overflow = 'auto';
        
        // Reset forms when closing
        const form = modal.querySelector('form');
        if (form) {
            form.reset();
        }
        
        // Hide success messages
        const successMessages = modal.querySelectorAll('[id$="-success"]');
        successMessages.forEach(msg => {
            msg.style.display = 'none';
        });
        
        // Show forms if they were hidden
        const forms = modal.querySelectorAll('form');
        forms.forEach(form => {
            form.style.display = 'block';
        });

        // Hide ROI results
        const roiResults = modal.querySelector('#roi-results');
        if (roiResults) {
            roiResults.style.display = 'none';
        }
    }

    // ROI Calculator
    function calculateROI(e) {
        e.preventDefault();
        
        const currentDebt = parseFloat(document.getElementById('current-debt').value) || 0;
        const traditionalSalary = parseFloat(document.getElementById('traditional-salary').value) || 0;
        const prospectforgeSalary = parseFloat(document.getElementById('prospectforge-salary').value) || 0;
        
        // Calculate advantages
        const annualAdvantage = prospectforgeSalary - traditionalSalary;
        const fiveYearAdvantage = annualAdvantage * 5;
        
        // Calculate debt payoff acceleration (simplified calculation)
        const traditionalMonthlyPayment = Math.max(currentDebt * 0.01, 350); // Minimum payment assumption
        const prospectforgeMonthlyPayment = traditionalMonthlyPayment + (annualAdvantage / 12) * 0.5; // Assuming 50% of extra income goes to debt
        
        const traditionalPayoffMonths = currentDebt > 0 ? Math.ceil(currentDebt / traditionalMonthlyPayment) : 0;
        const prospectforgePayoffMonths = currentDebt > 0 ? Math.ceil(currentDebt / prospectforgeMonthlyPayment) : 0;
        const monthsSaved = traditionalPayoffMonths - prospectforgePayoffMonths;
        
        // Display results
        document.getElementById('annual-advantage').textContent = `$${annualAdvantage.toLocaleString()}`;
        document.getElementById('five-year-advantage').textContent = `$${fiveYearAdvantage.toLocaleString()}`;
        document.getElementById('debt-acceleration').textContent = monthsSaved > 0 ? 
            `${Math.round(monthsSaved / 12 * 10) / 10} years faster` : 
            'Debt-free immediately';
        
        document.getElementById('roi-results').style.display = 'block';
        
        // Scroll to results
        document.getElementById('roi-results').scrollIntoView({ 
            behavior: 'smooth', 
            block: 'nearest' 
        });
    }

    // Student signup handler
    function handleStudentSignup(e) {
        e.preventDefault();
        
        const formData = {
            name: document.getElementById('student-name').value,
            email: document.getElementById('student-email').value,
            university: document.getElementById('student-university').value,
            graduationYear: document.getElementById('graduation-year').value,
            interests: document.getElementById('student-interests').value,
            timestamp: new Date().toISOString(),
            type: 'student'
        };
        
        // Validate form
        if (!validateStudentForm(formData)) {
            return;
        }
        
        // Simulate form submission
        submitForm(formData, 'student')
            .then(() => {
                showSuccessMessage('student');
                // Track conversion (in real implementation, you'd use analytics)
                trackConversion('student_signup', formData);
            })
            .catch(error => {
                showErrorMessage('student', error.message);
            });
    }

    // Mentor signup handler
    function handleMentorSignup(e) {
        e.preventDefault();
        
        const formData = {
            name: document.getElementById('mentor-name').value,
            email: document.getElementById('mentor-email').value,
            company: document.getElementById('mentor-company').value,
            industry: document.getElementById('mentor-industry').value,
            experience: document.getElementById('experience-level').value,
            problems: document.getElementById('mentor-problems').value,
            timestamp: new Date().toISOString(),
            type: 'mentor'
        };
        
        // Validate form
        if (!validateMentorForm(formData)) {
            return;
        }
        
        // Simulate form submission
        submitForm(formData, 'mentor')
            .then(() => {
                showSuccessMessage('mentor');
                // Track conversion
                trackConversion('mentor_signup', formData);
            })
            .catch(error => {
                showErrorMessage('mentor', error.message);
            });
    }

    // Form validation
    function validateStudentForm(data) {
        const requiredFields = ['name', 'email', 'university', 'graduationYear', 'interests'];
        
        for (const field of requiredFields) {
            if (!data[field] || data[field].trim() === '') {
                alert(`Please fill in the ${field.replace(/([A-Z])/g, ' $1').toLowerCase()} field.`);
                return false;
            }
        }
        
        if (!isValidEmail(data.email)) {
            alert('Please enter a valid email address.');
            return false;
        }
        
        return true;
    }

    function validateMentorForm(data) {
        const requiredFields = ['name', 'email', 'company', 'industry', 'experience', 'problems'];
        
        for (const field of requiredFields) {
            if (!data[field] || data[field].trim() === '') {
                alert(`Please fill in the ${field.replace(/([A-Z])/g, ' $1').toLowerCase()} field.`);
                return false;
            }
        }
        
        if (!isValidEmail(data.email)) {
            alert('Please enter a valid email address.');
            return false;
        }
        
        return true;
    }

    function isValidEmail(email) {
        const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
        return emailRegex.test(email);
    }

    // Form submission simulation
    function submitForm(formData, type) {
        return new Promise((resolve, reject) => {
            // Simulate API call delay
            setTimeout(() => {
                // In a real implementation, this would be an actual API call
                console.log(`${type} form submitted:`, formData);
                
                // Store in localStorage for demo purposes
                const existingData = JSON.parse(localStorage.getItem('prospectforge_submissions') || '[]');
                existingData.push(formData);
                localStorage.setItem('prospectforge_submissions', JSON.stringify(existingData));
                
                resolve({ success: true, id: Date.now() });
            }, 1000);
        });
    }

    // Success/Error message handlers
    function showSuccessMessage(type) {
        const form = document.getElementById(`${type}-signup`);
        const successMessage = document.getElementById(`${type}-success`);
        
        if (form && successMessage) {
            form.style.display = 'none';
            successMessage.style.display = 'block';
            
            // Auto-close modal after 3 seconds
            setTimeout(() => {
                const modal = document.getElementById(`${type}-modal`);
                if (modal) {
                    closeModal(modal);
                }
            }, 3000);
        }
    }

    function showErrorMessage(type, message) {
        alert(`Error: ${message}. Please try again.`);
    }

    // Analytics tracking (placeholder)
    function trackConversion(event, data) {
        // In a real implementation, you would integrate with Google Analytics, Facebook Pixel, etc.
        console.log(`Conversion tracked: ${event}`, data);
        
        // Example: Google Analytics 4 event
        if (typeof gtag !== 'undefined') {
            gtag('event', event, {
                'custom_parameter_1': data.type,
                'value': 1
            });
        }
    }

    // Intersection Observer for animations
    function setupScrollAnimations() {
        const observerOptions = {
            threshold: 0.1,
            rootMargin: '0px 0px -50px 0px'
        };

        const observer = new IntersectionObserver((entries) => {
            entries.forEach(entry => {
                if (entry.isIntersecting) {
                    entry.target.classList.add('fade-in');
                }
            });
        }, observerOptions);

        // Observe elements for animation
        const animateElements = document.querySelectorAll('.problem-card, .solution-card, .benefit-card, .step');
        animateElements.forEach(el => observer.observe(el));
    }

    // Performance optimization
    function optimizePerformance() {
        // Lazy load images when they come into view
        if ('IntersectionObserver' in window) {
            const imageObserver = new IntersectionObserver((entries, observer) => {
                entries.forEach(entry => {
                    if (entry.isIntersecting) {
                        const img = entry.target;
                        img.src = img.dataset.src;
                        img.classList.remove('lazy');
                        imageObserver.unobserve(img);
                    }
                });
            });

            document.querySelectorAll('img[data-src]').forEach(img => {
                imageObserver.observe(img);
            });
        }
    }

    // Error handling
    window.addEventListener('error', function(e) {
        console.error('JavaScript error occurred:', e.error);
        // In production, you might want to send this to an error tracking service
    });

    // Service Worker registration for PWA capabilities (optional)
    function registerServiceWorker() {
        if ('serviceWorker' in navigator) {
            navigator.serviceWorker.register('/sw.js')
                .then(registration => {
                    console.log('SW registered: ', registration);
                })
                .catch(registrationError => {
                    console.log('SW registration failed: ', registrationError);
                });
        }
    }

    // Initialize when DOM is loaded
    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', init);
    } else {
        init();
    }

    // Additional initialization after page load
    window.addEventListener('load', function() {
        setupScrollAnimations();
        optimizePerformance();
        // registerServiceWorker(); // Uncomment if you want PWA features
    });

    // Handle page visibility changes
    document.addEventListener('visibilitychange', function() {
        if (document.hidden) {
            // Page is hidden, pause any animations or intervals
            console.log('Page hidden');
        } else {
            // Page is visible again
            console.log('Page visible');
        }
    });

    // Expose some functions globally for debugging
    window.ProspectForge = {
        openModal,
        closeModal,
        trackConversion
    };

})();

// Additional utility functions
const Utils = {
    // Format currency
    formatCurrency: function(amount) {
        return new Intl.NumberFormat('en-US', {
            style: 'currency',
            currency: 'USD',
            minimumFractionDigits: 0,
            maximumFractionDigits: 0
        }).format(amount);
    },

    // Debounce function for performance
    debounce: function(func, wait, immediate) {
        let timeout;
        return function executedFunction() {
            const context = this;
            const args = arguments;
            const later = function() {
                timeout = null;
                if (!immediate) func.apply(context, args);
            };
            const callNow = immediate && !timeout;
            clearTimeout(timeout);
            timeout = setTimeout(later, wait);
            if (callNow) func.apply(context, args);
        };
    },

    // Throttle function for scroll events
    throttle: function(func, limit) {
        let inThrottle;
        return function() {
            const args = arguments;
            const context = this;
            if (!inThrottle) {
                func.apply(context, args);
                inThrottle = true;
                setTimeout(() => inThrottle = false, limit);
            }
        };
    },

    // Get URL parameters
    getUrlParameter: function(name) {
        name = name.replace(/[\[]/, '\\[').replace(/[\]]/, '\\]');
        const regex = new RegExp('[\\?&]' + name + '=([^&#]*)');
        const results = regex.exec(location.search);
        return results === null ? '' : decodeURIComponent(results[1].replace(/\+/g, ' '));
    }
};

// Check for URL parameters and auto-open modals
(function() {
    const action = Utils.getUrlParameter('action');
    if (action) {
        setTimeout(() => {
            switch(action) {
                case 'student':
                    window.ProspectForge.openModal('student-modal');
                    break;
                case 'mentor':
                    window.ProspectForge.openModal('mentor-modal');
                    break;
                case 'calculator':
                    window.ProspectForge.openModal('roi-modal');
                    break;
            }
        }, 1000);
    }
})();