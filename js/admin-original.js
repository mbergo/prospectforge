/**
 * ProspectForge Admin Dashboard JavaScript
 * Handles application management, filtering, and status updates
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

    // Initialize when DOM is loaded
    document.addEventListener('DOMContentLoaded', function() {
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

        // Modal close buttons
        const closeButtons = document.querySelectorAll('[data-modal]');
        closeButtons.forEach(button => {
            button.addEventListener('click', function(e) {
                e.preventDefault();
                const modalId = this.getAttribute('data-modal');
                closeModal(modalId);
            });
        });

        // Close modal when clicking outside
        window.addEventListener('click', function(e) {
            if (e.target.classList.contains('modal')) {
                const modalId = e.target.id;
                closeModal(modalId);
            }
        });

        // Escape key to close modals
        document.addEventListener('keydown', function(e) {
            if (e.key === 'Escape') {
                const openModal = document.querySelector('.modal.show');
                if (openModal) {
                    closeModal(openModal.id);
                }
            }
        });
    }

    /**
     * Setup tab switching functionality
     */
    function setupTabSwitching() {
        window.switchTab = function(tabId) {
            // Update tab buttons
            document.querySelectorAll('.tab-btn').forEach(btn => {
                btn.classList.remove('active');
            });
            document.querySelector(`[data-tab="${tabId}"]`).classList.add('active');

            // Update tab content
            document.querySelectorAll('.tab-content').forEach(content => {
                content.classList.remove('active');
            });
            document.getElementById(`${tabId}-tab`).classList.add('active');
        };
    }

    /**
     * Setup modal handling
     */
    function setupModalHandling() {
        window.openModal = function(modalId) {
            const modal = document.getElementById(modalId);
            if (modal) {
                modal.classList.add('show');
                document.body.style.overflow = 'hidden';
            }
        };

        window.closeModal = function(modalId) {
            const modal = document.getElementById(modalId);
            if (modal && modal.classList.contains('show')) {
                modal.classList.remove('show');
                document.body.style.overflow = '';
            }
        };
    }

    /**
     * Setup search and filter functionality
     */
    function setupFilters() {
        // Student filters
        const studentSearch = document.getElementById('student-search');
        const studentStatusFilter = document.getElementById('student-status-filter');

        if (studentSearch) {
            studentSearch.addEventListener('input', debounce(function() {
                currentFilters.students.search = this.value;
                currentPage.students = 1;
                loadStudentApplications();
            }, 300));
        }

        if (studentStatusFilter) {
            studentStatusFilter.addEventListener('change', function() {
                currentFilters.students.status = this.value;
                currentPage.students = 1;
                loadStudentApplications();
            });
        }

        // Mentor filters
        const mentorSearch = document.getElementById('mentor-search');
        const mentorStatusFilter = document.getElementById('mentor-status-filter');

        if (mentorSearch) {
            mentorSearch.addEventListener('input', debounce(function() {
                currentFilters.mentors.search = this.value;
                currentPage.mentors = 1;
                loadMentorApplications();
            }, 300));
        }

        if (mentorStatusFilter) {
            mentorStatusFilter.addEventListener('change', function() {
                currentFilters.mentors.status = this.value;
                currentPage.mentors = 1;
                loadMentorApplications();
            });
        }
    }

    /**
     * Load dashboard statistics
     */
    async function loadDashboardStats() {
        try {
            // Load both student and mentor counts
            const [studentResponse, mentorResponse] = await Promise.all([
                fetch('tables/student_applications'),
                fetch('tables/mentor_applications')
            ]);

            if (studentResponse.ok && mentorResponse.ok) {
                const studentData = await studentResponse.json();
                const mentorData = await mentorResponse.json();

                const studentCount = studentData.total || 0;
                const mentorCount = mentorData.total || 0;
                const pendingCount = (studentData.data?.filter(app => app.application_status === 'pending') || []).length +
                                   (mentorData.data?.filter(app => app.application_status === 'pending') || []).length;
                const totalCount = studentCount + mentorCount;

                // Update stat cards
                document.getElementById('student-count').textContent = studentCount;
                document.getElementById('mentor-count').textContent = mentorCount;
                document.getElementById('pending-count').textContent = pendingCount;
                document.getElementById('total-count').textContent = totalCount;
            }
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

            const response = await fetch(`tables/student_applications?${params}`);
            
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

            const response = await fetch(`tables/mentor_applications?${params}`);
            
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
     * Render student applications table
     */
    function renderStudentApplications(applications, meta) {
        const tbody = document.getElementById('student-applications');
        
        if (!applications.length) {
            tbody.innerHTML = `
                <tr>
                    <td colspan="7" style="text-align: center; padding: 40px; color: #666;">
                        <i class="fas fa-inbox"></i>
                        No student applications found.
                    </td>
                </tr>
            `;
            return;
        }

        tbody.innerHTML = applications.map(app => `
            <tr>
                <td>${escapeHtml(app.full_name || 'N/A')}</td>
                <td>${escapeHtml(app.email || 'N/A')}</td>
                <td>${escapeHtml(app.university || 'N/A')}</td>
                <td>${escapeHtml(app.graduation_year || 'N/A')}</td>
                <td>
                    <span class="status-badge ${app.application_status || 'pending'}">
                        ${(app.application_status || 'pending').charAt(0).toUpperCase() + (app.application_status || 'pending').slice(1)}
                    </span>
                </td>
                <td>${formatDate(app.created_at)}</td>
                <td>
                    <button class="action-btn btn-view" onclick="viewApplication('${app.id}', 'student')">
                        <i class="fas fa-eye"></i> View
                    </button>
                </td>
            </tr>
        `).join('');
    }

    /**
     * Render mentor applications table
     */
    function renderMentorApplications(applications, meta) {
        const tbody = document.getElementById('mentor-applications');
        
        if (!applications.length) {
            tbody.innerHTML = `
                <tr>
                    <td colspan="7" style="text-align: center; padding: 40px; color: #666;">
                        <i class="fas fa-inbox"></i>
                        No mentor applications found.
                    </td>
                </tr>
            `;
            return;
        }

        tbody.innerHTML = applications.map(app => `
            <tr>
                <td>${escapeHtml(app.full_name || 'N/A')}</td>
                <td>${escapeHtml(app.email || 'N/A')}</td>
                <td>${escapeHtml(app.company || 'N/A')}</td>
                <td>${escapeHtml(app.industry || 'N/A')}</td>
                <td>
                    <span class="status-badge ${app.application_status || 'pending'}">
                        ${(app.application_status || 'pending').charAt(0).toUpperCase() + (app.application_status || 'pending').slice(1)}
                    </span>
                </td>
                <td>${formatDate(app.created_at)}</td>
                <td>
                    <button class="action-btn btn-view" onclick="viewApplication('${app.id}', 'mentor')">
                        <i class="fas fa-eye"></i> View
                    </button>
                </td>
            </tr>
        `).join('');
    }

    /**
     * View application details
     */
    window.viewApplication = async function(applicationId, type) {
        try {
            const response = await fetch(`tables/${type}_applications/${applicationId}`);
            
            if (!response.ok) {
                throw new Error(`HTTP error! status: ${response.status}`);
            }

            const application = await response.json();
            currentApplication = application;
            currentApplicationType = type;
            
            renderApplicationDetails(application, type);
            openModal('application-modal');

        } catch (error) {
            console.error('Error loading application details:', error);
            alert('Error loading application details. Please try again.');
        }
    };

    /**
     * Render application details in modal
     */
    function renderApplicationDetails(application, type) {
        const modalTitle = document.getElementById('modal-title');
        const detailsContainer = document.getElementById('application-details');
        const statusSelect = document.getElementById('status-select');
        const notesTextarea = document.getElementById('admin-notes');

        modalTitle.textContent = `${type === 'student' ? 'Student' : 'Mentor'} Application - ${application.full_name}`;
        
        if (type === 'student') {
            detailsContainer.innerHTML = `
                <div class="detail-section">
                    <h4>Personal Information</h4>
                    <div class="detail-grid">
                        <div class="detail-item">
                            <span class="detail-label">Full Name</span>
                            <span class="detail-value">${escapeHtml(application.full_name || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Email</span>
                            <span class="detail-value">${escapeHtml(application.email || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Phone</span>
                            <span class="detail-value">${escapeHtml(application.phone || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">University</span>
                            <span class="detail-value">${escapeHtml(application.university || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Graduation Year</span>
                            <span class="detail-value">${escapeHtml(application.graduation_year || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Major</span>
                            <span class="detail-value">${escapeHtml(application.major || 'N/A')}</span>
                        </div>
                    </div>
                </div>
                
                <div class="detail-section">
                    <h4>Application Details</h4>
                    <div class="detail-item">
                        <span class="detail-label">Current Situation</span>
                        <span class="detail-value">${escapeHtml(application.current_situation || 'N/A')}</span>
                    </div>
                    <div class="detail-item">
                        <span class="detail-label">Interests</span>
                        <div class="detail-text-area">${escapeHtml(application.interests || 'N/A')}</div>
                    </div>
                    <div class="detail-item">
                        <span class="detail-label">Why Join ProspectForge</span>
                        <div class="detail-text-area">${escapeHtml(application.why_join || 'N/A')}</div>
                    </div>
                    <div class="detail-item">
                        <span class="detail-label">Skills & Experience</span>
                        <div class="detail-text-area">${escapeHtml(application.skills || 'N/A')}</div>
                    </div>
                </div>
            `;
        } else {
            detailsContainer.innerHTML = `
                <div class="detail-section">
                    <h4>Personal Information</h4>
                    <div class="detail-grid">
                        <div class="detail-item">
                            <span class="detail-label">Full Name</span>
                            <span class="detail-value">${escapeHtml(application.full_name || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Email</span>
                            <span class="detail-value">${escapeHtml(application.email || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Phone</span>
                            <span class="detail-value">${escapeHtml(application.phone || 'N/A')}</span>
                        </div>
                    </div>
                </div>
                
                <div class="detail-section">
                    <h4>Professional Information</h4>
                    <div class="detail-grid">
                        <div class="detail-item">
                            <span class="detail-label">Company</span>
                            <span class="detail-value">${escapeHtml(application.company || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Job Title</span>
                            <span class="detail-value">${escapeHtml(application.job_title || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Industry</span>
                            <span class="detail-value">${escapeHtml(application.industry || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Years of Experience</span>
                            <span class="detail-value">${escapeHtml(application.years_experience || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Company Size</span>
                            <span class="detail-value">${escapeHtml(application.company_size || 'N/A')}</span>
                        </div>
                        <div class="detail-item">
                            <span class="detail-label">Time Commitment</span>
                            <span class="detail-value">${escapeHtml(application.time_commitment || 'N/A')}</span>
                        </div>
                    </div>
                </div>
                
                <div class="detail-section">
                    <h4>Application Details</h4>
                    <div class="detail-item">
                        <span class="detail-label">Business Problems</span>
                        <div class="detail-text-area">${escapeHtml(application.business_problems || 'N/A')}</div>
                    </div>
                    <div class="detail-item">
                        <span class="detail-label">Mentorship Experience</span>
                        <div class="detail-text-area">${escapeHtml(application.mentorship_experience || 'N/A')}</div>
                    </div>
                    <div class="detail-item">
                        <span class="detail-label">Expectations</span>
                        <div class="detail-text-area">${escapeHtml(application.expectations || 'N/A')}</div>
                    </div>
                    <div class="detail-item">
                        <span class="detail-label">Background</span>
                        <div class="detail-text-area">${escapeHtml(application.background || 'N/A')}</div>
                    </div>
                </div>
            `;
        }

        // Set current status in select
        statusSelect.value = application.application_status || 'pending';
        
        // Set current notes
        notesTextarea.value = application.notes || '';
    }

    /**
     * Update application status
     */
    window.updateApplicationStatus = async function() {
        if (!currentApplication || !currentApplicationType) return;

        try {
            const newStatus = document.getElementById('status-select').value;
            
            const response = await fetch(`tables/${currentApplicationType}_applications/${currentApplication.id}`, {
                method: 'PATCH',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify({
                    application_status: newStatus
                })
            });

            if (!response.ok) {
                throw new Error(`HTTP error! status: ${response.status}`);
            }

            // Update local application object
            currentApplication.application_status = newStatus;
            
            // Refresh the appropriate table
            if (currentApplicationType === 'student') {
                loadStudentApplications();
            } else {
                loadMentorApplications();
            }

            // Refresh stats
            loadDashboardStats();

            alert('Status updated successfully!');

        } catch (error) {
            console.error('Error updating status:', error);
            alert('Error updating status. Please try again.');
        }
    };

    /**
     * Save admin notes
     */
    window.saveNotes = async function() {
        if (!currentApplication || !currentApplicationType) return;

        try {
            const notes = document.getElementById('admin-notes').value;
            
            const response = await fetch(`tables/${currentApplicationType}_applications/${currentApplication.id}`, {
                method: 'PATCH',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify({
                    notes: notes
                })
            });

            if (!response.ok) {
                throw new Error(`HTTP error! status: ${response.status}`);
            }

            // Update local application object
            currentApplication.notes = notes;

            alert('Notes saved successfully!');

        } catch (error) {
            console.error('Error saving notes:', error);
            alert('Error saving notes. Please try again.');
        }
    };

    /**
     * Render pagination controls
     */
    function renderPagination(type, data) {
        const paginationContainer = document.getElementById(`${type}-pagination`);
        const infoContainer = document.getElementById(`${type}-pagination-info`);
        
        const currentPageNum = data.page || 1;
        const totalPages = Math.ceil((data.total || 0) / (data.limit || 10));
        const startItem = ((currentPageNum - 1) * (data.limit || 10)) + 1;
        const endItem = Math.min(currentPageNum * (data.limit || 10), data.total || 0);

        // Update info
        infoContainer.textContent = `Showing ${startItem}-${endItem} of ${data.total || 0} results`;

        // Generate pagination buttons
        let paginationHTML = '';
        
        // Previous button
        if (currentPageNum > 1) {
            paginationHTML += `<button class="pagination-btn" onclick="changePage('${type}', ${currentPageNum - 1})">
                <i class="fas fa-chevron-left"></i>
            </button>`;
        }

        // Page numbers
        for (let i = Math.max(1, currentPageNum - 2); i <= Math.min(totalPages, currentPageNum + 2); i++) {
            paginationHTML += `<button class="pagination-btn ${i === currentPageNum ? 'active' : ''}" 
                onclick="changePage('${type}', ${i})">${i}</button>`;
        }

        // Next button
        if (currentPageNum < totalPages) {
            paginationHTML += `<button class="pagination-btn" onclick="changePage('${type}', ${currentPageNum + 1})">
                <i class="fas fa-chevron-right"></i>
            </button>`;
        }

        paginationContainer.innerHTML = paginationHTML;
    }

    /**
     * Change page
     */
    window.changePage = function(type, page) {
        if (type === 'student') {
            currentPage.students = page;
            loadStudentApplications();
        } else {
            currentPage.mentors = page;
            loadMentorApplications();
        }
    };

    /**
     * Utility functions
     */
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

    function escapeHtml(text) {
        const div = document.createElement('div');
        div.textContent = text;
        return div.innerHTML;
    }

    function formatDate(timestamp) {
        if (!timestamp) return 'N/A';
        const date = new Date(timestamp);
        return date.toLocaleDateString() + ' ' + date.toLocaleTimeString();
    }

})();