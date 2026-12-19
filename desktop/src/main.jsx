import React from 'react';
import { createRoot } from 'react-dom/client';
import './styles.css';
import App from './App.jsx';
import { QuickCapture } from './ui/QuickCapture.jsx';

// The ⌥Space panel loads the same page with #capture.
createRoot(document.getElementById('root')).render(location.hash === '#capture' ? <QuickCapture /> : <App />);
