// Problems Page JavaScript
// Handles dropdown functionality and modal triggers

(function() {
    'use strict';

    // Initialize when DOM is loaded
    function initProblemsPage() {
        setupCategoryToggles();
        setupModalTriggers();
        // Open first category by default
        setTimeout(() => {
            toggleCategory('digital-marketing');
        }, 100);
    }

    // Setup category dropdown toggles
    function setupCategoryToggles() {
        const categoryHeaders = document.querySelectorAll('.category-header');
        
        categoryHeaders.forEach(header => {
            const categoryId = header.getAttribute('data-category');
            
            header.addEventListener('click', function() {
                toggleCategory(categoryId);
            });
        });
    }

    // Setup modal triggers for CTAs
    function setupModalTriggers() {
        // Student signup triggers
        const studentTriggers = document.querySelectorAll('#join-student-problems, #student-waitlist-footer');
        studentTriggers.forEach(trigger => {
            trigger.addEventListener('click', function() {
                window.location.href = 'student-waitlist.html';
            });
        });

        // Mentor signup triggers
        const mentorTriggers = document.querySelectorAll('#become-mentor-problems, #mentor-signup-footer');
        mentorTriggers.forEach(trigger => {
            trigger.addEventListener('click', function() {
                window.location.href = 'mentor-waitlist.html';
            });
        });

        // Join waitlist nav trigger - opens selection modal
        const navWaitlistTrigger = document.getElementById('join-waitlist-nav');
        if (navWaitlistTrigger) {
            navWaitlistTrigger.addEventListener('click', function() {
                openModal('waitlist-selection-modal');
            });
        }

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

    // Toggle category dropdown
    window.toggleCategory = function(categoryId) {
        const categoryContent = document.getElementById(categoryId);
        
        if (!categoryContent) {
            console.error('Category content not found:', categoryId);
            return;
        }
        
        const categoryHeader = categoryContent.previousElementSibling;
        const allContents = document.querySelectorAll('.category-content');
        const allHeaders = document.querySelectorAll('.category-header');
        
        // Close all other categories
        allContents.forEach(content => {
            if (content.id !== categoryId) {
                content.classList.remove('active');
            }
        });
        
        allHeaders.forEach(header => {
            if (header !== categoryHeader) {
                header.classList.remove('active');
            }
        });
        
        // Toggle current category
        categoryContent.classList.toggle('active');
        categoryHeader.classList.toggle('active');
        
        // Smooth scroll to category if it's being opened
        if (categoryContent.classList.contains('active')) {
            categoryHeader.scrollIntoView({ 
                behavior: 'smooth', 
                block: 'nearest' 
            });
        }
    };

    // Modal functions (reuse from main.js)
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

    // Track category interactions
    function trackCategoryView(categoryId) {
        // In a real implementation, you would send this to analytics
        console.log(`Category viewed: ${categoryId}`);
        
        if (typeof gtag !== 'undefined') {
            gtag('event', 'category_view', {
                'category_name': categoryId,
                'page_location': window.location.href
            });
        }
    }

    // Add tracking to category toggles
    const originalToggleCategory = window.toggleCategory;
    window.toggleCategory = function(categoryId) {
        originalToggleCategory(categoryId);
        
        // Track if category is being opened
        const categoryContent = document.getElementById(categoryId);
        if (categoryContent.classList.contains('active')) {
            trackCategoryView(categoryId);
        }
    };

    // Search functionality (future enhancement)
    function setupSearch() {
        const searchInput = document.getElementById('problem-search');
        if (searchInput) {
            searchInput.addEventListener('input', function() {
                const searchTerm = this.value.toLowerCase();
                const problemItems = document.querySelectorAll('.problem-item');
                
                problemItems.forEach(item => {
                    const title = item.querySelector('h4').textContent.toLowerCase();
                    const description = item.querySelector('p').textContent.toLowerCase();
                    const skills = item.querySelector('.skills-gained').textContent.toLowerCase();
                    
                    if (title.includes(searchTerm) || 
                        description.includes(searchTerm) || 
                        skills.includes(searchTerm)) {
                        item.style.display = 'block';
                    } else {
                        item.style.display = 'none';
                    }
                });
            });
        }
    }

    // Initialize when DOM is ready
    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', initProblemsPage);
    } else {
        initProblemsPage();
    }

    // Add smooth scrolling for anchor links
    document.querySelectorAll('a[href^="#"]').forEach(anchor => {
        anchor.addEventListener('click', function (e) {
            e.preventDefault();
            const target = document.querySelector(this.getAttribute('href'));
            if (target) {
                target.scrollIntoView({
                    behavior: 'smooth',
                    block: 'start'
                });
            }
        });
    });

})();