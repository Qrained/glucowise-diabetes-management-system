// Admin Dashboard JavaScript

document.addEventListener('DOMContentLoaded', function() {
    // Initialize the registration chart
    
    
    // Add smooth scrolling for navigation
    addSmoothScrolling();
    
    // Add notification functionality
    
});

function addSmoothScrolling() {
    // Add smooth scrolling to navigation links
    const navLinks = document.querySelectorAll('.nav-item');
    navLinks.forEach(link => {
        link.addEventListener('click', function(e) {
            e.preventDefault();
            
            // Remove active class from all nav items
            navLinks.forEach(nav => nav.classList.remove('active'));
            
            // Add active class to clicked item
            this.classList.add('active');
            
            // If it's a real link, navigate to it
            if (this.href && this.href !== window.location.href) {
                window.location.href = this.href;
            }
        });
    });
}

function toggleUserMenu() {
    const dropdown = document.getElementById('userDropdown');
    if (dropdown) {
        dropdown.classList.toggle('show');
    }
}

// Close user menu when clicking outside
document.addEventListener('click', function(e) {
    const dropdown = document.getElementById('userDropdown');
    const userMenu = document.querySelector('.user-menu');
    
    if (dropdown && userMenu && !userMenu.contains(e.target)) {
        dropdown.classList.remove('show');
    }
});