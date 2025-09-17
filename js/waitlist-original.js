// Waitlist Pages JavaScript
// Handles form submissions and interactions for both student and mentor waitlist pages

(function() {
    'use strict';

    // Initialize when DOM is loaded
    function initWaitlistPage() {
        setupFormHandlers();
        setupScrollToForm();
        setupFormValidation();
    }

    // Setup form handlers
    function setupFormHandlers() {
        // Student waitlist form
        const studentForm = document.getElementById('student-waitlist-form');
        if (studentForm) {
            studentForm.addEventListener('submit', handleStudentWaitlist);
        }

        // Mentor application form
        const mentorForm = document.getElementById('mentor-application-form');
        if (mentorForm) {
            mentorForm.addEventListener('submit', handleMentorApplication);
        }
    }

    // Setup scroll to form functionality
    function setupScrollToForm() {
        window.scrollToForm = function() {
            const formSection = document.getElementById('waitlist-form');
            if (formSection) {
                const headerHeight = document.querySelector('.header').offsetHeight;
                const targetPosition = formSection.offsetTop - headerHeight - 20;
                
                window.scrollTo({
                    top: targetPosition,
                    behavior: 'smooth'
                });
            }
        };
    }

    // Setup real-time form validation
    function setupFormValidation() {
        const forms = document.querySelectorAll('.waitlist-form');
        
        forms.forEach(form => {
            const inputs = form.querySelectorAll('input, select, textarea');
            
            inputs.forEach(input => {
                input.addEventListener('blur', validateField);
                input.addEventListener('input', clearFieldError);
            });
        });
    }

    // Handle student waitlist submission
    function handleStudentWaitlist(e) {
        e.preventDefault();
        
        const formData = {
            full_name: `${document.getElementById('first-name').value} ${document.getElementById('last-name').value}`,
            email: document.getElementById('email').value,
            phone: document.getElementById('phone') ? document.getElementById('phone').value : '',
            university: document.getElementById('university').value,
            graduation_year: document.getElementById('graduation-year').value,
            major: document.getElementById('major').value || '',
            gpa: document.getElementById('gpa') ? document.getElementById('gpa').value : '',
            interests: document.getElementById('interests').value,
            current_situation: document.getElementById('current-status').value,
            why_join: document.getElementById('goals') ? document.getElementById('goals').value : '',
            skills: document.getElementById('experience') ? document.getElementById('experience').value : '',
            availability: document.getElementById('availability') ? document.getElementById('availability').value : 'ASAP',
            application_status: 'pending'
        };
        
        // Validate form
        if (!validateStudentWaitlistForm(formData)) {
            return;
        }
        
        // Show loading state
        showFormLoading(true);
        
        // Submit to API
        submitStudentApplication(formData)
            .then(() => {
                showSuccessMessage();
                trackConversion('student_waitlist_signup', formData);
                
                // Send to analytics
                if (typeof gtag !== 'undefined') {
                    gtag('event', 'generate_lead', {
                        'currency': 'USD',
                        'value': 75000, // Potential value
                        'lead_type': 'student_waitlist'
                    });
                }
            })
            .catch(error => {
                showFormError('Failed to submit application. Please try again.');
                console.error('Submission error:', error);
            })
            .finally(() => {
                showFormLoading(false);
            });
    }

    // Handle mentor application submission
    function handleMentorApplication(e) {
        e.preventDefault();
        
        const formData = {
            full_name: `${document.getElementById('first-name').value} ${document.getElementById('last-name').value}`,
            email: document.getElementById('email').value,
            phone: document.getElementById('phone') ? document.getElementById('phone').value : '',
            company: document.getElementById('company').value,
            job_title: document.getElementById('title').value,
            industry: document.getElementById('industry').value,
            years_experience: document.getElementById('experience').value,
            company_size: document.getElementById('company-size').value,
            business_problems: document.getElementById('challenges').value,
            mentorship_experience: document.getElementById('mentoring-experience') ? document.getElementById('mentoring-experience').value : 'None',
            time_commitment: document.getElementById('time-commitment').value,
            expectations: document.getElementById('motivation') ? document.getElementById('motivation').value : '',
            background: document.getElementById('success-metrics') ? document.getElementById('success-metrics').value : '',
            application_status: 'pending'
        };
        
        // Validate form
        if (!validateMentorApplicationForm(formData)) {
            return;
        }
        
        // Show loading state
        showFormLoading(true);
        
        // Submit to API
        submitMentorApplication(formData)
            .then(() => {
                showSuccessMessage();
                trackConversion('mentor_application_submit', formData);
                
                // Send to analytics
                if (typeof gtag !== 'undefined') {
                    gtag('event', 'generate_lead', {
                        'currency': 'USD',
                        'value': 25000, // Potential value from mentorship
                        'lead_type': 'mentor_application'
                    });
                }
            })
            .catch(error => {
                showFormError('Failed to submit application. Please try again.');
                console.error('Submission error:', error);
            })
            .finally(() => {
                showFormLoading(false);
            });
    }

    // Form validation functions
    function validateStudentWaitlistForm(data) {
        const requiredFieldIds = [
            'first-name', 'last-name', 'email', 'university', 
            'graduation-year', 'current-status', 'interests'
        ];
        
        return validateRequiredFieldsById(requiredFieldIds) && 
               validateEmail(data.email);
    }

    function validateMentorApplicationForm(data) {
        const requiredFieldIds = [
            'first-name', 'last-name', 'email', 'company', 'title',
            'industry', 'company-size', 'experience', 'challenges',
            'time-commitment'
        ];
        
        const backgroundCheck = document.getElementById('background-check');
        const isBackgroundCheckRequired = backgroundCheck && !backgroundCheck.checked;
        
        if (isBackgroundCheckRequired) {
            showFieldError(backgroundCheck.closest('.form-group'), 'You must agree to a background check');
            backgroundCheck.focus();
            return false;
        }
        
        return validateRequiredFieldsById(requiredFieldIds) && 
               validateEmail(data.email);
    }

    function validateRequiredFieldsById(requiredFieldIds) {
        for (const fieldId of requiredFieldIds) {
            const fieldElement = document.getElementById(fieldId);
            if (fieldElement && (!fieldElement.value || fieldElement.value.trim() === '')) {
                showFieldError(fieldElement, 'This field is required');
                fieldElement.focus();
                return false;
            }
        }
        return true;
    }

    function validateEmail(email) {
        const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
        const isValid = emailRegex.test(email);
        
        if (!isValid) {
            const emailField = document.getElementById('email');
            if (emailField) {
                showFieldError(emailField, 'Please enter a valid email address');
                emailField.focus();
            }
        }
        
        return isValid;
    }

    // Field validation
    function validateField(e) {
        const field = e.target;
        const value = field.value.trim();
        
        // Clear any existing errors
        clearFieldError(e);
        
        // Check if required field is empty
        if (field.hasAttribute('required') && !value) {
            showFieldError(field, 'This field is required');
            return false;
        }
        
        // Email validation
        if (field.type === 'email' && value) {
            const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
            if (!emailRegex.test(value)) {
                showFieldError(field, 'Please enter a valid email address');
                return false;
            }
        }
        
        // Textarea minimum length
        if (field.tagName === 'TEXTAREA' && field.hasAttribute('required') && value.length < 10) {
            showFieldError(field, 'Please provide more detail (at least 10 characters)');
            return false;
        }
        
        return true;
    }

    function showFieldError(field, message) {
        clearFieldError({ target: field });
        
        field.style.borderColor = '#e74c3c';
        
        const errorDiv = document.createElement('div');
        errorDiv.className = 'field-error';
        errorDiv.style.cssText = 'color: #e74c3c; font-size: 0.85rem; margin-top: 0.25rem;';
        errorDiv.textContent = message;
        
        field.parentNode.appendChild(errorDiv);
    }

    function clearFieldError(e) {
        const field = e.target;
        field.style.borderColor = '#e9ecef';
        
        const existingError = field.parentNode.querySelector('.field-error');
        if (existingError) {
            existingError.remove();
        }
    }

    // Submit student application to API
    async function submitStudentApplication(formData) {
        try {
            console.log('Submitting student application:', formData);
            
            const response = await fetch('tables/student_applications', {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify(formData)
            });

            if (!response.ok) {
                throw new Error(`HTTP error! status: ${response.status}`);
            }

            const result = await response.json();
            console.log('Student application submitted successfully:', result);
            return result;
        } catch (error) {
            console.error('Error submitting student application:', error);
            throw error;
        }
    }

    // Submit mentor application to API
    async function submitMentorApplication(formData) {
        try {
            console.log('Submitting mentor application:', formData);
            
            const response = await fetch('tables/mentor_applications', {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify(formData)
            });

            if (!response.ok) {
                throw new Error(`HTTP error! status: ${response.status}`);
            }

            const result = await response.json();
            console.log('Mentor application submitted successfully:', result);
            return result;
        } catch (error) {
            console.error('Error submitting mentor application:', error);
            throw error;
        }
    }

    // UI state management
    function showFormLoading(loading) {
        const submitBtn = document.querySelector('.btn-large');
        const btnText = submitBtn.querySelector('.btn-text');
        const btnLoading = submitBtn.querySelector('.btn-loading');
        
        if (loading) {
            submitBtn.disabled = true;
            submitBtn.style.opacity = '0.8';
            btnText.style.display = 'none';
            btnLoading.style.display = 'inline-block';
        } else {
            submitBtn.disabled = false;
            submitBtn.style.opacity = '1';
            btnText.style.display = 'inline-block';
            btnLoading.style.display = 'none';
        }
    }

    function showSuccessMessage() {
        const form = document.querySelector('.waitlist-form');
        const successMessage = document.getElementById('success-message');
        
        if (form && successMessage) {
            form.style.display = 'none';
            successMessage.style.display = 'block';
            
            // Scroll to success message
            successMessage.scrollIntoView({ 
                behavior: 'smooth', 
                block: 'center' 
            });
        }
    }

    function showFormError(message) {
        // Create or update error message
        let errorDiv = document.querySelector('.form-error');
        
        if (!errorDiv) {
            errorDiv = document.createElement('div');
            errorDiv.className = 'form-error';
            errorDiv.style.cssText = `
                background: #fee2e2;
                border: 1px solid #fecaca;
                color: #dc2626;
                padding: 1rem;
                border-radius: 8px;
                margin-bottom: 1.5rem;
                text-align: center;
            `;
            
            const form = document.querySelector('.waitlist-form');
            form.insertBefore(errorDiv, form.firstChild);
        }
        
        errorDiv.textContent = message;
        errorDiv.scrollIntoView({ behavior: 'smooth', block: 'center' });
    }

    // Analytics tracking
    function trackConversion(event, data) {
        console.log(`Conversion tracked: ${event}`, data);
        
        // Google Analytics 4
        if (typeof gtag !== 'undefined') {
            gtag('event', event, {
                'form_type': data.type,
                'source': data.source,
                'timestamp': data.timestamp
            });
        }
        
        // Facebook Pixel
        if (typeof fbq !== 'undefined') {
            fbq('track', 'Lead', {
                content_category: data.type,
                value: data.type === 'student_waitlist' ? 75000 : 25000,
                currency: 'USD'
            });
        }
    }

    // Form auto-save (optional feature)
    function setupAutoSave() {
        const forms = document.querySelectorAll('.waitlist-form');
        
        forms.forEach(form => {
            const inputs = form.querySelectorAll('input, select, textarea');
            const formId = form.id;
            
            // Load saved data
            loadSavedFormData(formId, inputs);
            
            // Save on input
            inputs.forEach(input => {
                input.addEventListener('input', debounce(() => {
                    saveFormData(formId, inputs);
                }, 1000));
            });
        });
    }

    function saveFormData(formId, inputs) {
        const data = {};
        inputs.forEach(input => {
            if (input.type === 'checkbox') {
                data[input.id] = input.checked;
            } else {
                data[input.id] = input.value;
            }
        });
        
        localStorage.setItem(`form_save_${formId}`, JSON.stringify(data));
    }

    function loadSavedFormData(formId, inputs) {
        const savedData = localStorage.getItem(`form_save_${formId}`);
        if (savedData) {
            try {
                const data = JSON.parse(savedData);
                inputs.forEach(input => {
                    if (data[input.id] !== undefined) {
                        if (input.type === 'checkbox') {
                            input.checked = data[input.id];
                        } else {
                            input.value = data[input.id];
                        }
                    }
                });
            } catch (error) {
                console.error('Error loading saved form data:', error);
            }
        }
    }

    function debounce(func, wait) {
        let timeout;
        return function executedFunction(...args) {
            const later = () => {
                clearTimeout(timeout);
                func(...args);
            };
            clearTimeout(timeout);
            timeout = setTimeout(later, wait);
        };
    }

    // Initialize when DOM is ready
    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', initWaitlistPage);
    } else {
        initWaitlistPage();
    }

    // Initialize auto-save after page load
    window.addEventListener('load', setupAutoSave);

})();