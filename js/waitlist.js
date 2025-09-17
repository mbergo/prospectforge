// Waitlist Pages JavaScript - Azure Version
// Handles form submissions and interactions for both student and mentor waitlist pages

(function() {
    'use strict';

    // Load API configuration
    function loadApiConfig() {
        const script = document.createElement('script');
        script.src = '/js/config.js';
        document.head.appendChild(script);
    }

    // Initialize when DOM is loaded
    function initWaitlistPage() {
        loadApiConfig();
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
                // Clear error on focus
                input.addEventListener('focus', function() {
                    clearFieldError(this);
                });

                // Validate on blur
                input.addEventListener('blur', function() {
                    if (this.hasAttribute('required') && !this.value.trim()) {
                        showFieldError(this, 'This field is required');
                    } else if (this.type === 'email' && this.value && !validateEmail(this.value)) {
                        showFieldError(this, 'Please enter a valid email address');
                    }
                });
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
            major: document.getElementById('major') ? document.getElementById('major').value : '',
            gpa: document.getElementById('gpa') ? document.getElementById('gpa').value : '',
            current_situation: document.getElementById('current-status').value,
            interests: document.getElementById('interests').value,
            why_join: document.getElementById('why-join') ? document.getElementById('why-join').value : '',
            skills: document.getElementById('skills') ? document.getElementById('skills').value : '',
            availability: document.getElementById('start-date') ? document.getElementById('start-date').value : 'ASAP',
            application_status: 'pending'
        };

        // Validate form
        if (!validateStudentWaitlistForm(formData)) {
            return;
        }

        // Show loading state
        showFormLoading(true);

        // Submit to Azure API
        submitStudentWaitlist(formData)
            .then(() => {
                showSuccessMessage();
                trackConversion('student_waitlist_signup', formData);

                // Send to analytics
                if (typeof gtag !== 'undefined') {
                    gtag('event', 'generate_lead', {
                        'currency': 'USD',
                        'value': 5000,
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

        // Submit to Azure API
        submitMentorApplication(formData)
            .then(() => {
                showSuccessMessage();
                trackConversion('mentor_application_submit', formData);

                // Send to analytics
                if (typeof gtag !== 'undefined') {
                    gtag('event', 'generate_lead', {
                        'currency': 'USD',
                        'value': 25000,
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

    // Submit student waitlist to Azure API
    async function submitStudentWaitlist(formData) {
        try {
            console.log('Submitting student waitlist:', formData);

            // Get API URL from config
            const apiUrl = window.getApiUrl ?
                window.getApiUrl('STUDENT_APPLICATIONS') :
                '/api/student-applications';

            const response = await fetch(apiUrl, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify(formData)
            });

            if (!response.ok) {
                const errorData = await response.json();
                throw new Error(errorData.error || `HTTP error! status: ${response.status}`);
            }

            const result = await response.json();
            console.log('Student application submitted successfully:', result);

            // Store in localStorage as backup
            storeApplicationLocally('student', formData);

            return result;
        } catch (error) {
            console.error('Error submitting student application:', error);
            // Fallback to localStorage if API fails
            storeApplicationLocally('student', formData);
            throw error;
        }
    }

    // Submit mentor application to Azure API
    async function submitMentorApplication(formData) {
        try {
            console.log('Submitting mentor application:', formData);

            // Get API URL from config
            const apiUrl = window.getApiUrl ?
                window.getApiUrl('MENTOR_APPLICATIONS') :
                '/api/mentor-applications';

            const response = await fetch(apiUrl, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify(formData)
            });

            if (!response.ok) {
                const errorData = await response.json();
                throw new Error(errorData.error || `HTTP error! status: ${response.status}`);
            }

            const result = await response.json();
            console.log('Mentor application submitted successfully:', result);

            // Store in localStorage as backup
            storeApplicationLocally('mentor', formData);

            return result;
        } catch (error) {
            console.error('Error submitting mentor application:', error);
            // Fallback to localStorage if API fails
            storeApplicationLocally('mentor', formData);
            throw error;
        }
    }

    // Store application locally as backup
    function storeApplicationLocally(type, formData) {
        const storageKey = `prospectforge_${type}_applications`;
        const existingData = JSON.parse(localStorage.getItem(storageKey) || '[]');

        formData.submitted_at = new Date().toISOString();
        formData.synced = false;  // Mark as not synced with server

        existingData.push(formData);
        localStorage.setItem(storageKey, JSON.stringify(existingData));

        console.log(`${type} application stored locally as backup`);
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

    // Helper functions
    function validateEmail(email) {
        const re = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
        return re.test(email);
    }

    function showFieldError(field, message) {
        const formGroup = field.closest('.form-group');
        if (!formGroup) return;

        clearFieldError(field);

        const errorDiv = document.createElement('div');
        errorDiv.className = 'field-error';
        errorDiv.textContent = message;
        errorDiv.style.color = '#e74c3c';
        errorDiv.style.fontSize = '0.875rem';
        errorDiv.style.marginTop = '0.25rem';

        formGroup.appendChild(errorDiv);
        field.classList.add('error');
        field.style.borderColor = '#e74c3c';
    }

    function clearFieldError(field) {
        const formGroup = field.closest('.form-group');
        if (!formGroup) return;

        const existingError = formGroup.querySelector('.field-error');
        if (existingError) {
            existingError.remove();
        }

        field.classList.remove('error');
        field.style.borderColor = '';
    }

    function showFormError(message) {
        const form = document.querySelector('.waitlist-form');

        // Remove existing error
        const existingError = document.querySelector('.form-error-message');
        if (existingError) {
            existingError.remove();
        }

        const errorDiv = document.createElement('div');
        errorDiv.className = 'form-error-message';
        errorDiv.innerHTML = `
            <div style="background: #fee; color: #e74c3c; padding: 1rem; border-radius: 8px; margin: 1rem 0;">
                <strong>Error:</strong> ${message}
            </div>
        `;

        form.insertBefore(errorDiv, form.firstChild);

        // Scroll to error
        errorDiv.scrollIntoView({ behavior: 'smooth', block: 'center' });

        // Auto-remove after 5 seconds
        setTimeout(() => {
            errorDiv.remove();
        }, 5000);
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
        form.style.display = 'none';

        const successDiv = document.createElement('div');
        successDiv.className = 'success-message';
        successDiv.innerHTML = `
            <div style="text-align: center; padding: 3rem;">
                <div style="font-size: 4rem; margin-bottom: 1rem;">🎉</div>
                <h2 style="color: #27ae60; margin-bottom: 1rem;">Application Submitted Successfully!</h2>
                <p style="font-size: 1.125rem; color: #7f8c8d; margin-bottom: 2rem;">
                    Thank you for your interest in ProspectForge. We'll review your application and get back to you within 48 hours.
                </p>
                <button onclick="location.reload()" class="btn btn-primary">Submit Another Application</button>
            </div>
        `;

        form.parentNode.replaceChild(successDiv, form);

        // Scroll to success message
        successDiv.scrollIntoView({ behavior: 'smooth', block: 'center' });
    }

    function trackConversion(eventName, data) {
        console.log(`Tracking conversion: ${eventName}`, data);
        // Additional tracking logic here
    }

    // Initialize on DOM ready
    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', initWaitlistPage);
    } else {
        initWaitlistPage();
    }

})();