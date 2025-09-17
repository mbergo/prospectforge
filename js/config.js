// Azure API Configuration
// This file is dynamically updated during deployment
// For local development, update the BASE_URL to your local Azure Functions URL

window.API_CONFIG = {
    // Azure Functions API URL
    BASE_URL: 'https://func-prospectforge-api-71205.azurewebsites.net/api',

    ENDPOINTS: {
        STUDENT_APPLICATIONS: '/student-applications',
        MENTOR_APPLICATIONS: '/mentor-applications',
        UPDATE_APPLICATION: '/applications'
    }
};

// Helper function to get full API URL
window.getApiUrl = function(endpoint) {
    const base = window.API_CONFIG.BASE_URL;
    const path = window.API_CONFIG.ENDPOINTS[endpoint];
    return `${base}${path}`;
};