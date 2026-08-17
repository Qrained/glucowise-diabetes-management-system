// Session Timeout Management
class SessionTimeout {
    constructor() {
        this.timeoutDuration = 20 * 60 * 1000; // 20 minutes in milliseconds
        this.warningTime = 5 * 60 * 1000; // 5 minutes warning before timeout
        this.timeoutId = null;
        this.warningTimeoutId = null;
        this.isWarningShown = false;
        
        this.init();
    }
    
    init() {
        // Start the timeout timer
        this.resetTimeout();
        
        // Listen for user activity events
        this.bindActivityEvents();
        
        // Check for existing warning on page load
        this.checkExistingWarning();
    }
    
    bindActivityEvents() {
        const events = [
            'mousedown', 'mousemove', 'keypress', 'scroll', 'touchstart', 'click'
        ];
        
        events.forEach(event => {
            document.addEventListener(event, () => {
                this.resetTimeout();
            }, true);
        });
    }
    
    resetTimeout() {
        // Clear existing timeouts
        if (this.timeoutId) {
            clearTimeout(this.timeoutId);
        }
        if (this.warningTimeoutId) {
            clearTimeout(this.warningTimeoutId);
        }
        
        // Hide warning if it's showing
        this.hideWarning();
        
        // Set new warning timeout (15 minutes)
        this.warningTimeoutId = setTimeout(() => {
            this.showWarning();
        }, this.timeoutDuration - this.warningTime);
        
        // Set new logout timeout (20 minutes)
        this.timeoutId = setTimeout(() => {
            this.logout();
        }, this.timeoutDuration);
    }
    
    showWarning() {
        if (this.isWarningShown) return;
        
        this.isWarningShown = true;
        
        // Create warning modal
        const warningModal = document.createElement('div');
        warningModal.id = 'session-warning-modal';
        warningModal.innerHTML = `
            <div class="warning-overlay">
                <div class="warning-content">
                    <div class="warning-icon">
                        <i class="fas fa-exclamation-triangle"></i>
                    </div>
                    <h3>Session Timeout Warning</h3>
                    <p>You will be automatically logged out in <span id="countdown">5:00</span> due to inactivity.</p>
                    <p>Click anywhere or perform any action to stay logged in.</p>
                    <div class="warning-actions">
                        <button id="stay-logged-in" class="btn-primary">Stay Logged In</button>
                        <button id="logout-now" class="btn-secondary">Logout Now</button>
                    </div>
                </div>
            </div>
        `;
        
        document.body.appendChild(warningModal);
        
        // Add styles
        this.addWarningStyles();
        
        // Start countdown
        this.startCountdown();
        
        // Bind warning actions
        document.getElementById('stay-logged-in').addEventListener('click', () => {
            this.hideWarning();
            this.resetTimeout();
        });
        
        document.getElementById('logout-now').addEventListener('click', () => {
            this.logout();
        });
        
        // Hide warning on any activity
        this.bindActivityEvents();
    }
    
    hideWarning() {
        const warningModal = document.getElementById('session-warning-modal');
        if (warningModal) {
            warningModal.remove();
        }
        this.isWarningShown = false;
    }
    
    startCountdown() {
        let timeLeft = 5 * 60; // 5 minutes in seconds
        const countdownElement = document.getElementById('countdown');
        
        const countdownInterval = setInterval(() => {
            const minutes = Math.floor(timeLeft / 60);
            const seconds = timeLeft % 60;
            
            countdownElement.textContent = `${minutes}:${seconds.toString().padStart(2, '0')}`;
            
            timeLeft--;
            
            if (timeLeft < 0) {
                clearInterval(countdownInterval);
            }
        }, 1000);
    }
    
    logout() {
        // Show logout message
        const logoutModal = document.createElement('div');
        logoutModal.innerHTML = `
            <div class="warning-overlay">
                <div class="warning-content">
                    <div class="warning-icon">
                        <i class="fas fa-sign-out-alt"></i>
                    </div>
                    <h3>Session Expired</h3>
                    <p>You have been logged out due to inactivity.</p>
                    <p>Redirecting to login page...</p>
                </div>
            </div>
        `;
        
        document.body.appendChild(logoutModal);
        
        // Redirect to logout page after 2 seconds
        setTimeout(() => {
            window.location.href = 'logout.php';
        }, 2000);
    }
    
    addWarningStyles() {
        if (document.getElementById('session-timeout-styles')) return;
        
        const styles = document.createElement('style');
        styles.id = 'session-timeout-styles';
        styles.textContent = `
            .warning-overlay {
                position: fixed;
                top: 0;
                left: 0;
                width: 100%;
                height: 100%;
                background: rgba(0, 0, 0, 0.8);
                display: flex;
                justify-content: center;
                align-items: center;
                z-index: 10000;
                animation: fadeIn 0.3s ease;
            }
            
            .warning-content {
                background: white;
                padding: 30px;
                border-radius: 12px;
                text-align: center;
                max-width: 400px;
                box-shadow: 0 10px 30px rgba(0, 0, 0, 0.3);
                animation: slideIn 0.3s ease;
            }
            
            .warning-icon {
                font-size: 48px;
                color: #ffc107;
                margin-bottom: 20px;
            }
            
            .warning-content h3 {
                color: #333;
                margin-bottom: 15px;
                font-size: 24px;
            }
            
            .warning-content p {
                color: #666;
                margin-bottom: 10px;
                line-height: 1.5;
            }
            
            #countdown {
                font-weight: bold;
                color: #dc3545;
                font-size: 18px;
            }
            
            .warning-actions {
                margin-top: 25px;
                display: flex;
                gap: 15px;
                justify-content: center;
            }
            
            .btn-primary, .btn-secondary {
                padding: 10px 20px;
                border: none;
                border-radius: 6px;
                cursor: pointer;
                font-weight: 600;
                transition: all 0.2s ease;
            }
            
            .btn-primary {
                background: #007bff;
                color: white;
            }
            
            .btn-primary:hover {
                background: #0056b3;
            }
            
            .btn-secondary {
                background: #6c757d;
                color: white;
            }
            
            .btn-secondary:hover {
                background: #545b62;
            }
            
            @keyframes fadeIn {
                from { opacity: 0; }
                to { opacity: 1; }
            }
            
            @keyframes slideIn {
                from { transform: translateY(-50px); opacity: 0; }
                to { transform: translateY(0); opacity: 1; }
            }
        `;
        
        document.head.appendChild(styles);
    }
    
    checkExistingWarning() {
        // Check if there's already a warning showing
        if (document.getElementById('session-warning-modal')) {
            this.isWarningShown = true;
        }
    }
}

// Initialize session timeout when DOM is loaded
document.addEventListener('DOMContentLoaded', function() {
    new SessionTimeout();
});
