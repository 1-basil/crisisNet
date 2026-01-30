# Project Name: Real-Time Disaster Alert & Communication System

## Problem Statement ID: 
CS04DS

## Team Name
<CodeBlaze>

## College Name
<St Joseph Engineering College>  


---

## Problem Statement

Natural and man-made disasters such as floods, earthquakes, cyclones, fires, and industrial accidents require **immediate and reliable communication** between authorities and the public.  
However, existing systems often suffer from delayed alerts, lack of real-time updates, limited reach, and poor coordination between agencies.

This delay can lead to:
- Loss of human life  
- Delayed emergency response  
- Panic due to misinformation  
- Inefficient resource allocation  

There is a strong need for a **centralized, real-time disaster alert system** that ensures timely, accurate, and multi-channel communication to both authorities and citizens.

---

## Proposed Solution

We propose a **Real-Time Disaster Alert & Communication System** that enables authorities to instantly broadcast verified disaster alerts to the public while maintaining two-way communication.

Key features include:
- Centralized alert management dashboard for authorities
- Real-time alert broadcasting to the public
- Location-based alert targeting
- Multi-channel notifications (web, mobile, SMS/email – simulated or real)
- Live status updates and safety instructions
- Role-based access for disaster management officials

The system ensures **fast dissemination, reduced misinformation, and improved coordination** during emergency situations.

---

## Innovation & Creativity

- **Single source of truth** for disaster alerts to prevent conflicting information  
- **Location-aware alerts** so users receive only relevant warnings  
- **Authority-to-public real-time push model** instead of delayed reporting  
- **Scalable architecture** that can integrate with sensors, weather APIs, or government systems in the future  
- Designed with **simplicity and accessibility** for use during high-stress situations  

---

## Technical Complexity & Stack

**Frontend**
- HTML, CSS, JavaScript  
- (Optional) React / Flutter Web for UI  

**Backend**
- Python (Flask / FastAPI) or Node.js  
- REST APIs for alert creation and distribution  

**Database**
- SQLite / PostgreSQL / MongoDB  

**Real-Time Communication**
- WebSockets / Firebase / Socket.IO  

**APIs & Tools**
- Maps API (for location-based alerts)
- Git & GitHub for version control  

**Deployment (Optional)**
- Docker
- Cloud platform (Render / Firebase / Railway)

---

## Usability & Impact

**Target Users**
- Disaster management authorities
- Emergency responders
- General public

**User Interaction**
- Authorities create and update disaster alerts through an admin dashboard  
- Public users receive instant alerts with clear instructions  
- Users can view active alerts, affected areas, and safety guidelines  

**Real-World Impact**
- Faster emergency response  
- Reduced casualties and confusion  
- Improved disaster preparedness and awareness  
- Reliable communication during critical situations  

---

## Setup Instructions

### Prerequisites
- Git
- Python 3.x / Node.js (based on implementation)
- Internet connection

### Steps to Run Locally
```bash
# Clone the repository
git clone <https://github.com/1-basil/crisisNet.git>

# Navigate to project directory
cd disaster-alert-system

# Install dependencies
pip install -r requirements.txt
# OR
npm install

# Run the application
python app.py
# OR
npm start