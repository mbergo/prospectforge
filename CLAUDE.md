# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

ProspectForge is a mentorship platform website connecting struggling Gen Z graduates with successful entrepreneurs. This is a multi-page static website with JavaScript interactivity for forms, modals, and dynamic content.

## Development Commands

```bash
# Run locally (requires web server)
python3 -m http.server 8000
# or
npx http-server

# Open in browser
open http://localhost:8000

# Test responsive design
# Use browser dev tools responsive mode (Chrome: F12 → Toggle device toolbar)
```

## Architecture Overview

### Page Structure
The website consists of 6 interconnected HTML pages:
- **index.html** - Main landing page with all key sections
- **problems.html** - Interactive problem explorer with categorized examples
- **student-waitlist.html** - Student application with comprehensive form
- **mentor-waitlist.html** - Mentor application with business problem identification
- **mission.html** - Mission statement and vision
- **admin.html** - Dashboard for managing applications (admin only)

### JavaScript Architecture
Each page has corresponding JavaScript files in `js/`:
- **main.js** - Core functionality: navigation, modals, ROI calculator, cross-page routing
- **waitlist.js** - Form submissions for both student/mentor applications
- **problems.js** - Interactive dropdowns and problem filtering
- **mission.js** - Mission page modal handling
- **admin.js** - Application management with RESTful API integration

All JS files follow IIFE pattern for encapsulation and expose global functions via window object when needed for cross-page interaction.

### CSS Organization
- **style.css** - Shared components, header/footer, modals, common utilities
- Page-specific CSS files extend base styles without duplication

## Key Implementation Patterns

### Modal System
Three distinct modal implementations:
1. **Waitlist selection modal** (index.html) - Routes to student/mentor paths
2. **Application modals** - Full-screen forms with validation
3. **Admin detail modal** - Application review interface

All modals follow pattern:
- Triggered via data attributes or function calls
- Closed via ESC key, close button, or outside click
- Body scroll lock when open

### Form Handling Pattern
```javascript
// Standard form submission flow
1. Client-side validation
2. Collect form data
3. POST to RESTful API endpoint
4. Show success/error modal
5. Store in localStorage (backup)
```

### Navigation System
- Fixed header with smooth scroll to anchors
- Mobile hamburger menu with CSS-only animation
- Cross-page navigation maintains context via URL parameters
- Scroll offset calculation accounts for fixed header height

### RESTful API Integration
The application uses a built-in table storage system:
- **Endpoints**: `tables/student_applications`, `tables/mentor_applications`
- **Methods**: GET (paginated list), POST (create), PATCH (update)
- **Error handling**: Graceful fallback to localStorage
- **Admin operations**: Status updates and notes management

## Data Flow

1. **User Journey**:
   - Landing → Problem exploration → Waitlist selection → Application form → Submission

2. **Application Processing**:
   - Form data → API POST → Admin dashboard → Status updates → User notification (planned)

3. **Storage Strategy**:
   - Primary: RESTful API with persistent storage
   - Fallback: localStorage for offline/error scenarios
   - Admin: Real-time data fetching with pagination

## Important Conventions

### JavaScript Patterns
- Always use IIFE for file scope isolation
- Event delegation for dynamic content
- DOMContentLoaded for initialization
- Defensive programming with null checks

### Cross-Browser Compatibility
- CSS Grid with Flexbox fallbacks
- Intersection Observer for animations (with polyfill consideration)
- ES6+ features with assumed modern browser support

### Performance Considerations
- Lazy loading for below-fold content
- Debounced scroll events
- Efficient DOM queries cached at initialization

### Form Validation
- HTML5 validation as first layer
- JavaScript validation for complex rules
- Visual feedback via CSS classes
- Comprehensive error messages

## Common Tasks

### Adding a New Page
1. Create HTML file following existing header/footer structure
2. Create corresponding JS file in `js/` directory
3. Add page-specific CSS in `css/` directory
4. Update navigation in all existing pages
5. Add route handling in main.js if needed

### Modifying Forms
1. Update HTML structure maintaining data attributes
2. Adjust validation in waitlist.js
3. Update API schema if adding fields
4. Test submission flow end-to-end

### Updating Admin Dashboard
1. Modify admin.js for new functionality
2. Update API endpoints if needed
3. Ensure pagination handles new data
4. Test filtering and search capabilities

### Styling Changes
1. Use CSS variables in style.css for theme consistency
2. Follow BEM-like naming for new components
3. Ensure mobile responsiveness with media queries
4. Test across breakpoints: 320px, 768px, 1024px+