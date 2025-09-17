/**
 * ProspectForge Admin Dashboard JavaScript - Azure Version
 * Handles application management, filtering, and status updates with Azure Functions backend
 */

(function() {
    'use strict';

    // Global state
    let currentPage = {
        students: 1,
        mentors: 1
    };
    let currentFilters = {
        students: { search: '', status: '' },
        mentors: { search: '', status: '' }
    };
    let currentApplication = null;
    let currentApplicationType = null;

    // Load API configuration
    function loadApiConfig() {
        const script = document.createElement('script');
        script.src = '/js/config.js';
        document.head.appendChild(script);
        return new Promise(resolve => {
            script.onload = resolve;
        });
    }

    // Initialize when DOM is loaded
    document.addEventListener('DOMContentLoaded', async function() {
        await loadApiConfig();
        initializeAdminDashboard();
    });

    /**
     * Initialize the admin dashboard
     */
    function initializeAdminDashboard() {
        setupEventListeners();
        loadDashboardStats();
        loadStudentApplications();
        loadMentorApplications();
        setupTabSwitching();
        setupModalHandling();
        setupFilters();
    }

    /**
     * Setup event listeners
     */
    function setupEventListeners() {
        // Tab switching
        const tabButtons = document.querySelectorAll('.tab-btn');
        tabButtons.forEach(btn => {
            btn.addEventListener('click', function() {
                const tabId = this.dataset.tab;
                switchTab(tabId);
            });
        });

        // Search functionality
        const searchInputs = document.querySelectorAll('.search-input');
        searchInputs.forEach(input => {
            input.addEventListener('input', debounce(function() {
                const type = this.dataset.type;
                currentFilters[type].search = this.value;
                currentPage[type] = 1;
                if (type === 'students') {
                    loadStudentApplications();
                } else {
                    loadMentorApplications();
                }
            }, 300));
        });

        // Filter by status
        const statusFilters = document.querySelectorAll('.filter-status');
        statusFilters.forEach(filter => {
            filter.addEventListener('change', function() {
                const type = this.dataset.type;
                currentFilters[type].status = this.value;
                currentPage[type] = 1;
                if (type === 'students') {
                    loadStudentApplications();
                } else {
                    loadMentorApplications();
                }
            });
        });
    }

    /**
     * Load dashboard statistics
     */
    async function loadDashboardStats() {
        try {
            // Get counts from both endpoints
            const [studentResponse, mentorResponse] = await Promise.all([
                fetch(`${getApiUrl('STUDENT_APPLICATIONS')}?limit=1`),
                fetch(`${getApiUrl('MENTOR_APPLICATIONS')}?limit=1`)
            ]);

            const studentData = await studentResponse.json();
            const mentorData = await mentorResponse.json();

            // Update stats display
            document.getElementById('total-students').textContent = studentData.total || 0;
            document.getElementById('total-mentors').textContent = mentorData.total || 0;
            document.getElementById('pending-applications').textContent =
                (studentData.total || 0) + (mentorData.total || 0);

        } catch (error) {
            console.error('Error loading dashboard stats:', error);
        }
    }

    /**
     * Load student applications
     */
    window.loadStudentApplications = async function() {
        try {
            const tbody = document.getElementById('student-applications');
            tbody.innerHTML = `
                <tr class="loading-row">
                    <td colspan="7">
                        <div class="loading-spinner">
                            <i class="fas fa-spinner fa-spin"></i>
                            Loading applications...
                        </div>
                    </td>
                </tr>
            `;

            // Build query parameters
            const params = new URLSearchParams({
                page: currentPage.students,
                limit: 10
            });

            if (currentFilters.students.search) {
                params.append('search', currentFilters.students.search);
            }
            if (currentFilters.students.status) {
                params.append('status', currentFilters.students.status);
            }

            const response = await fetch(`${getApiUrl('STUDENT_APPLICATIONS')}?${params}`);

            if (!response.ok) {
                throw new Error(`HTTP error! status: ${response.status}`);
            }

            const data = await response.json();
            renderStudentApplications(data.data || [], data);
            renderPagination('student', data);

        } catch (error) {
            console.error('Error loading student applications:', error);
            document.getElementById('student-applications').innerHTML = `
                <tr>
                    <td colspan="7" style="text-align: center; padding: 40px; color: #e74c3c;">
                        <i class="fas fa-exclamation-triangle"></i>
                        Error loading applications. Please try again.
                    </td>
                </tr>
            `;
        }
    };

    /**
     * Load mentor applications
     */
    window.loadMentorApplications = async function() {
        try {
            const tbody = document.getElementById('mentor-applications');
            tbody.innerHTML = `
                <tr class="loading-row">
                    <td colspan="7">
                        <div class="loading-spinner">
                            <i class="fas fa-spinner fa-spin"></i>
                            Loading applications...
                        </div>
                    </td>
                </tr>
            `;

            // Build query parameters
            const params = new URLSearchParams({
                page: currentPage.mentors,
                limit: 10
            });

            if (currentFilters.mentors.search) {
                params.append('search', currentFilters.mentors.search);
            }
            if (currentFilters.mentors.status) {
                params.append('status', currentFilters.mentors.status);
            }

            const response = await fetch(`${getApiUrl('MENTOR_APPLICATIONS')}?${params}`);

            if (!response.ok) {
                throw new Error(`HTTP error! status: ${response.status}`);
            }

            const data = await response.json();
            renderMentorApplications(data.data || [], data);
            renderPagination('mentor', data);

        } catch (error) {
            console.error('Error loading mentor applications:', error);
            document.getElementById('mentor-applications').innerHTML = `
                <tr>
                    <td colspan="7" style="text-align: center; padding: 40px; color: #e74c3c;">
                        <i class="fas fa-exclamation-triangle"></i>
                        Error loading applications. Please try again.
                    </td>
                </tr>
            `;
        }
    };

    /**
     * Update application status
     */
    async function updateApplicationStatus(type, id, status, notes) {
        try {
            const apiUrl = `${window.API_CONFIG.BASE_URL}/applications/${type}/${id}`;

            const response = await fetch(apiUrl, {
                method: 'PATCH',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify({
                    application_status: status,
                    notes: notes
                })
            });

            if (!response.ok) {
                throw new Error(`HTTP error! status: ${response.status}`);
            }

            const updatedApplication = await response.json();
            console.log('Application updated:', updatedApplication);

            // Reload the appropriate list
            if (type === 'student') {
                loadStudentApplications();
            } else {
                loadMentorApplications();
            }

            // Close modal
            closeModal();

            // Show success message
            showNotification('Application status updated successfully', 'success');

        } catch (error) {
            console.error('Error updating application:', error);
            showNotification('Failed to update application status', 'error');
        }
    }

    /**
     * Render student applications table
     */
    function renderStudentApplications(applications, pageData) {
        const tbody = document.getElementById('student-applications');

        if (applications.length === 0) {
            tbody.innerHTML = `
                <tr>
                    <td colspan="7" style="text-align: center; padding: 40px; color: #7f8c8d;">
                        No student applications found
                    </td>
                </tr>
            `;
            return;
        }

        tbody.innerHTML = applications.map(app => `
            <tr>
                <td>${app.full_name}</td>
                <td>${app.email}</td>
                <td>${app.university}</td>
                <td>${app.graduation_year}</td>
                <td>
                    <span class="status-badge status-${app.application_status}">
                        ${app.application_status}
                    </span>
                </td>
                <td>${formatDate(app.created_at)}</td>
                <td>
                    <button class="btn-view" onclick="viewApplication('student', '${app.id}')">
                        View
                    </button>
                </td>
            </tr>
        `).join('');
    }

    /**
     * Render mentor applications table
     */
    function renderMentorApplications(applications, pageData) {
        const tbody = document.getElementById('mentor-applications');

        if (applications.length === 0) {
            tbody.innerHTML = `
                <tr>
                    <td colspan="7" style="text-align: center; padding: 40px; color: #7f8c8d;">
                        No mentor applications found
                    </td>
                </tr>
            `;
            return;
        }

        tbody.innerHTML = applications.map(app => `
            <tr>
                <td>${app.full_name}</td>
                <td>${app.email}</td>
                <td>${app.company}</td>
                <td>${app.job_title}</td>
                <td>
                    <span class="status-badge status-${app.application_status}">
                        ${app.application_status}
                    </span>
                </td>
                <td>${formatDate(app.created_at)}</td>
                <td>
                    <button class="btn-view" onclick="viewApplication('mentor', '${app.id}')">
                        View
                    </button>
                </td>
            </tr>
        `).join('');
    }

    /**
     * View application details
     */
    window.viewApplication = async function(type, id) {
        try {
            const apiUrl = type === 'student'
                ? `${getApiUrl('STUDENT_APPLICATIONS')}?search=${id}`
                : `${getApiUrl('MENTOR_APPLICATIONS')}?search=${id}`;

            const response = await fetch(apiUrl);
            const data = await response.json();

            if (data.data && data.data.length > 0) {
                const application = data.data.find(app => app.id === id);
                if (application) {
                    currentApplication = application;
                    currentApplicationType = type;
                    showApplicationModal(application, type);
                }
            }
        } catch (error) {
            console.error('Error viewing application:', error);
            showNotification('Failed to load application details', 'error');
        }
    };

    /**
     * Show application modal
     */
    function showApplicationModal(application, type) {
        const modal = document.getElementById('application-modal');
        const modalContent = document.getElementById('modal-application-details');

        if (type === 'student') {
            modalContent.innerHTML = `
                <h3>Student Application</h3>
                <div class="detail-grid">
                    <div class="detail-item">
                        <strong>Name:</strong> ${application.full_name}
                    </div>
                    <div class="detail-item">
                        <strong>Email:</strong> ${application.email}
                    </div>
                    <div class="detail-item">
                        <strong>Phone:</strong> ${application.phone || 'N/A'}
                    </div>
                    <div class="detail-item">
                        <strong>University:</strong> ${application.university}
                    </div>
                    <div class="detail-item">
                        <strong>Graduation Year:</strong> ${application.graduation_year}
                    </div>
                    <div class="detail-item">
                        <strong>Major:</strong> ${application.major || 'N/A'}
                    </div>
                    <div class="detail-item">
                        <strong>GPA:</strong> ${application.gpa || 'N/A'}
                    </div>
                    <div class="detail-item">
                        <strong>Current Situation:</strong> ${application.current_situation}
                    </div>
                    <div class="detail-item full-width">
                        <strong>Interests:</strong> ${application.interests}
                    </div>
                    ${application.why_join ? `
                        <div class="detail-item full-width">
                            <strong>Why Join:</strong> ${application.why_join}
                        </div>
                    ` : ''}
                    ${application.skills ? `
                        <div class="detail-item full-width">
                            <strong>Skills:</strong> ${application.skills}
                        </div>
                    ` : ''}
                    <div class="detail-item">
                        <strong>Availability:</strong> ${application.availability}
                    </div>
                    <div class="detail-item">
                        <strong>Status:</strong>
                        <span class="status-badge status-${application.application_status}">
                            ${application.application_status}
                        </span>
                    </div>
                    <div class="detail-item">
                        <strong>Submitted:</strong> ${formatDate(application.created_at)}
                    </div>
                </div>
            `;
        } else {
            modalContent.innerHTML = `
                <h3>Mentor Application</h3>
                <div class="detail-grid">
                    <div class="detail-item">
                        <strong>Name:</strong> ${application.full_name}
                    </div>
                    <div class="detail-item">
                        <strong>Email:</strong> ${application.email}
                    </div>
                    <div class="detail-item">
                        <strong>Phone:</strong> ${application.phone || 'N/A'}
                    </div>
                    <div class="detail-item">
                        <strong>Company:</strong> ${application.company}
                    </div>
                    <div class="detail-item">
                        <strong>Job Title:</strong> ${application.job_title}
                    </div>
                    <div class="detail-item">
                        <strong>Industry:</strong> ${application.industry}
                    </div>
                    <div class="detail-item">
                        <strong>Experience:</strong> ${application.years_experience}
                    </div>
                    <div class="detail-item">
                        <strong>Company Size:</strong> ${application.company_size}
                    </div>
                    <div class="detail-item">
                        <strong>Time Commitment:</strong> ${application.time_commitment}
                    </div>
                    <div class="detail-item full-width">
                        <strong>Business Problems:</strong> ${application.business_problems}
                    </div>
                    ${application.mentorship_experience ? `
                        <div class="detail-item full-width">
                            <strong>Mentorship Experience:</strong> ${application.mentorship_experience}
                        </div>
                    ` : ''}
                    ${application.expectations ? `
                        <div class="detail-item full-width">
                            <strong>Expectations:</strong> ${application.expectations}
                        </div>
                    ` : ''}
                    <div class="detail-item">
                        <strong>Status:</strong>
                        <span class="status-badge status-${application.application_status}">
                            ${application.application_status}
                        </span>
                    </div>
                    <div class="detail-item">
                        <strong>Submitted:</strong> ${formatDate(application.created_at)}
                    </div>
                </div>
            `;
        }

        // Set current status in dropdown
        document.getElementById('application-status').value = application.application_status;

        // Set notes
        document.getElementById('admin-notes').value = application.notes || '';

        // Show modal
        modal.style.display = 'flex';
    }

    /**
     * Close modal
     */
    function closeModal() {
        const modal = document.getElementById('application-modal');
        modal.style.display = 'none';
        currentApplication = null;
        currentApplicationType = null;
    }

    /**
     * Save application changes
     */
    window.saveApplicationChanges = function() {
        if (!currentApplication || !currentApplicationType) return;

        const newStatus = document.getElementById('application-status').value;
        const notes = document.getElementById('admin-notes').value;

        updateApplicationStatus(
            currentApplicationType,
            currentApplication.id,
            newStatus,
            notes
        );
    };

    /**
     * Setup modal handling
     */
    function setupModalHandling() {
        const modal = document.getElementById('application-modal');
        const closeBtn = document.querySelector('.modal-close');

        closeBtn.addEventListener('click', closeModal);

        window.addEventListener('click', function(event) {
            if (event.target === modal) {
                closeModal();
            }
        });
    }

    /**
     * Helper functions
     */
    function getApiUrl(endpoint) {
        if (window.API_CONFIG && window.getApiUrl) {
            return window.getApiUrl(endpoint);
        }
        // Fallback to relative URLs
        const endpoints = {
            STUDENT_APPLICATIONS: '/api/student-applications',
            MENTOR_APPLICATIONS: '/api/mentor-applications'
        };
        return endpoints[endpoint] || '/api';
    }

    function formatDate(dateString) {
        const date = new Date(dateString);
        return date.toLocaleDateString('en-US', {
            year: 'numeric',
            month: 'short',
            day: 'numeric',
            hour: '2-digit',
            minute: '2-digit'
        });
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

    function showNotification(message, type) {
        const notification = document.createElement('div');
        notification.className = `notification notification-${type}`;
        notification.textContent = message;
        notification.style.cssText = `
            position: fixed;
            top: 20px;
            right: 20px;
            padding: 15px 20px;
            background: ${type === 'success' ? '#27ae60' : '#e74c3c'};
            color: white;
            border-radius: 5px;
            box-shadow: 0 2px 10px rgba(0,0,0,0.1);
            z-index: 10000;
            animation: slideIn 0.3s ease-out;
        `;

        document.body.appendChild(notification);

        setTimeout(() => {
            notification.style.animation = 'slideOut 0.3s ease-in';
            setTimeout(() => {
                notification.remove();
            }, 300);
        }, 3000);
    }

    function switchTab(tabId) {
        // Update tab buttons
        document.querySelectorAll('.tab-btn').forEach(btn => {
            btn.classList.toggle('active', btn.dataset.tab === tabId);
        });

        // Update tab content
        document.querySelectorAll('.tab-content').forEach(content => {
            content.classList.toggle('active', content.id === tabId);
        });
    }

    function setupFilters() {
        // Additional filter setup if needed
    }

    function renderPagination(type, data) {
        const paginationContainer = document.getElementById(`${type}-pagination`);
        if (!paginationContainer) return;

        const totalPages = data.totalPages || Math.ceil(data.total / data.limit);
        const currentPage = data.page;

        let paginationHTML = '';

        if (currentPage > 1) {
            paginationHTML += `<button onclick="changePage('${type}', ${currentPage - 1})">Previous</button>`;
        }

        for (let i = 1; i <= totalPages; i++) {
            if (i === currentPage) {
                paginationHTML += `<span class="current-page">${i}</span>`;
            } else if (i === 1 || i === totalPages || (i >= currentPage - 2 && i <= currentPage + 2)) {
                paginationHTML += `<button onclick="changePage('${type}', ${i})">${i}</button>`;
            } else if (i === currentPage - 3 || i === currentPage + 3) {
                paginationHTML += `<span>...</span>`;
            }
        }

        if (currentPage < totalPages) {
            paginationHTML += `<button onclick="changePage('${type}', ${currentPage + 1})">Next</button>`;
        }

        paginationContainer.innerHTML = paginationHTML;
    }

    window.changePage = function(type, page) {
        if (type === 'student') {
            currentPage.students = page;
            loadStudentApplications();
        } else {
            currentPage.mentors = page;
            loadMentorApplications();
        }
    };

})();