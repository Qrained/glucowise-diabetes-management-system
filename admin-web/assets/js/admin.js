// Admin Dashboard JavaScript

document.addEventListener('DOMContentLoaded', function() {
    // Initialize the registration chart
    initRegistrationChart();
    
    // Add smooth scrolling for navigation
    addSmoothScrolling();
    
    // Add notification functionality
    addNotificationHandlers();
});

function initRegistrationChart() {
    const ctx = document.getElementById('registrationChart');
    if (!ctx) return;
    
    new Chart(ctx, {
        type: 'line',
        data: {
            labels: ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
            datasets: [{
                label: 'User Registrations',
                data: [65, 78, 90, 81, 96, 105, 120, 115, 130, 145, 160, 175],
                borderColor: '#4CAF50',
                backgroundColor: 'rgba(76, 175, 80, 0.1)',
                borderWidth: 3,
                fill: true,
                tension: 0.4,
                pointBackgroundColor: '#4CAF50',
                pointBorderColor: '#fff',
                pointBorderWidth: 2,
                pointRadius: 6,
                pointHoverRadius: 8
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
                legend: {
                    display: false
                }
            },
            scales: {
                x: {
                    grid: {
                        display: false
                    },
                    ticks: {
                        color: '#6c757d'
                    }
                },
                y: {
                    grid: {
                        color: 'rgba(0, 0, 0, 0.05)'
                    },
                    ticks: {
                        color: '#6c757d'
                    }
                }
            },
            elements: {
                point: {
                    hoverBackgroundColor: '#4CAF50'
                }
            }
        }
    });
}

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

function addNotificationHandlers() {
    const dropdown = document.getElementById('notificationDropdown');
    const badge = document.getElementById('notificationBadge');
    const list = document.getElementById('notificationList');
    const wrapper = document.querySelector('.notification-wrapper');

    if (!dropdown || !badge || !list || !wrapper || typeof ADMIN_ID === 'undefined' || !ADMIN_ID) {
        return;
    }

    async function fetchNotifications() {
        try {
            const res = await fetch(`http://localhost:3000/api/admin/${ADMIN_ID}/notifications?unread_only=false`);
            if (!res.ok) return;
            const data = await res.json();
            const notifs = Array.isArray(data) ? data : [];
            renderNotifications(notifs);
            updateBadge(notifs);
        } catch (e) {
            console.error('Error fetching admin notifications', e);
        }
    }

    function updateBadge(notifs) {
        const unread = notifs.filter(n => !n.isRead && !n.is_read).length;
        if (unread > 0) {
            badge.style.display = 'flex';
            badge.textContent = unread > 9 ? '9+' : unread;
        } else {
            badge.style.display = 'none';
        }
    }

    function renderNotifications(notifs) {
        list.innerHTML = '';
        if (!notifs.length) {
            list.innerHTML = '<div class="notification-empty">No notifications yet</div>';
            return;
        }

        notifs.forEach(n => {
            const item = document.createElement('div');
            const isUnread = n.isRead === false || n.is_read === 0;
            item.className = 'notification-item' + (isUnread ? ' unread' : '');
            item.innerHTML = `
                <div class="notification-icon-dot"></div>
                <div class="notification-content">
                    <div class="notification-title">${escapeHtml(n.title || '')}</div>
                    <div class="notification-text">${escapeHtml(n.content || '')}</div>
                    <div class="notification-time">${n.timeAgo || ''}</div>
                </div>
            `;
            item.addEventListener('click', () => {
                if (isUnread) {
                    markNotificationRead(n.id, item);
                }
                if (n.related_type === 'nutritionist_application') {
                    window.location.href = 'applications.php';
                }
            });
            list.appendChild(item);
        });
    }

    async function markNotificationRead(id, el) {
        try {
            const res = await fetch(`http://localhost:3000/api/admin/${ADMIN_ID}/notifications/${id}/read`, {
                method: 'PUT',
            });
            if (res.ok) {
                el.classList.remove('unread');
                fetchNotifications();
            }
        } catch (e) {
            console.error('Error marking notification read', e);
        }
    }

    window.markAllNotificationsRead = async function () {
        try {
            const res = await fetch(`http://localhost:3000/api/admin/${ADMIN_ID}/notifications/read-all`, {
                method: 'PUT',
            });
            if (res.ok) {
                document.querySelectorAll('.notification-item.unread').forEach(el => el.classList.remove('unread'));
                fetchNotifications();
            }
        } catch (e) {
            console.error('Error marking all notifications read', e);
        }
    };

    window.toggleNotifications = function () {
        dropdown.classList.toggle('show');
    };

    document.addEventListener('click', (e) => {
        if (!wrapper.contains(e.target)) {
            dropdown.classList.remove('show');
        }
    });

    function escapeHtml(str) {
        return String(str)
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;');
    }

    // initial load + refresh every minute
    fetchNotifications();
    setInterval(fetchNotifications, 60000);
}

// Add loading states for buttons
function addLoadingState(button) {
    const originalText = button.innerHTML;
    button.innerHTML = '<i class="fas fa-spinner fa-spin"></i> Loading...';
    button.disabled = true;
    
    // Remove loading state after 2 seconds (or when action completes)
    setTimeout(() => {
        button.innerHTML = originalText;
        button.disabled = false;
    }, 2000);
}

// Add click handlers for review buttons
document.addEventListener('click', function(e) {
    if (e.target.classList.contains('review-btn')) {
        addLoadingState(e.target);
        
        // Simulate API call
        setTimeout(() => {
            e.target.innerHTML = '<i class="fas fa-check"></i> Reviewed';
            e.target.style.background = '#28a745';
        }, 1500);
    }
});

// Add search functionality
const searchInput = document.querySelector('.search-bar input');
if (searchInput) {
    searchInput.addEventListener('input', function(e) {
        const searchTerm = e.target.value.toLowerCase();
        
        // Add search functionality here
        console.log('Searching for:', searchTerm);
    });
}

// Add responsive menu toggle for mobile
function toggleMobileMenu() {
    const sidebar = document.querySelector('.sidebar');
    sidebar.classList.toggle('mobile-open');
}

// Add mobile menu button if on mobile
if (window.innerWidth <= 768) {
    const header = document.querySelector('.header');
    const menuButton = document.createElement('button');
    menuButton.innerHTML = '<i class="fas fa-bars"></i>';
    menuButton.className = 'mobile-menu-btn';
    menuButton.onclick = toggleMobileMenu;
    header.insertBefore(menuButton, header.firstChild);
}

// User menu toggle functionality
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